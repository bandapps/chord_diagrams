#ifndef CHORD_DIAGRAMS_CHORD_SYNTH_H_
#define CHORD_DIAGRAMS_CHORD_SYNTH_H_

#include <algorithm>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <random>
#include <vector>

// Renders a picked chord as a WAV file without any audio samples.
//
// Each string is a Karplus-Strong loop: a short noise burst circulates in a
// delay line whose length sets the pitch, losing some treble and level on
// every pass. Two or three resonances per instrument imitate the body, or a
// pickup, an amplifier and a speaker follow for the electric guitar.
namespace chord_synth {

constexpr int kSampleRate = 44100;
constexpr int kWavHeaderSize = 44;
constexpr double kPi = 3.14159265358979323846;

struct Resonance {
  double frequency;
  double q;
  double amount;
};

struct Voice {
  double decay_seconds;   // time until a string has faded by 60 dB
  double damping;         // treble loss per pass, 0..0.5
  double softness;        // low-pass on the pluck, 0 = hard pick
  double pluck_position;  // fraction of the string length
  double ring_seconds;    // rest after the last string, until barely audible
  std::vector<Resonance> body;
};

enum class Amp { kNone, kClean, kCrunch };

inline const Voice& guitar_voice() {
  static const Voice voice{3.2, 0.45, 0.75, 0.22, 1.6,
      {{105, 4, 0.6}, {210, 4, 0.8}, {420, 5, 0.4}}};
  return voice;
}

inline const Voice& ukulele_voice() {
  static const Voice voice{1.4, 0.40, 0.60, 0.25, 0.9,
      {{300, 4, 0.9}, {560, 5, 0.5}}};
  return voice;
}

// Only the timing: add_electric_string() has its own string parameters.
inline const Voice& electric_voice() {
  static const Voice voice{0, 0, 0, 0, 4.0, {}};
  return voice;
}

// The strings are picked one after another, `interval` seconds apart.
inline int sample_count(const Voice& voice, size_t notes, double interval) {
  return static_cast<int>(
      ((notes - 1) * interval + voice.ring_seconds) * kSampleRate);
}

// Size in bytes of the 16-bit mono WAV that render_wav() writes.
inline int wav_size(const Voice& voice, size_t notes, double interval) {
  return kWavHeaderSize + sample_count(voice, notes, interval) * 2;
}

// Adds one plucked string to `mix`, starting at sample `offset`.
inline void add_string(
    std::vector<double>& mix, int offset, int midi_note, const Voice& voice,
    unsigned seed) {
  const double frequency = 440.0 * std::pow(2.0, (midi_note - 69) / 12.0);
  const double period = kSampleRate / frequency;
  // The loop delay is split into whole samples plus an all-pass for the
  // fraction. Without the fraction high notes would be audibly out of tune.
  const double remaining = period - voice.damping;
  const int delay = static_cast<int>(std::floor(remaining - 0.3));
  const double fraction = remaining - delay;
  const double allpass = (1.0 - fraction) / (1.0 + fraction);
  const double loop_gain =
      std::pow(10.0, -3.0 * period / (kSampleRate * voice.decay_seconds));

  // Pluck: low-passed noise, zero mean, normalized so strings match in level.
  // mt19937 output is fixed by the standard, so every platform sounds alike.
  const int burst_length = static_cast<int>(period);
  std::mt19937 random(seed);
  std::vector<double> burst(burst_length);
  double low_pass = 0.0;
  double mean = 0.0;
  for (double& value : burst) {
    const double noise = random() / 2147483648.0 - 1.0;
    low_pass += (1.0 - voice.softness) * (noise - low_pass);
    value = low_pass;
    mean += value;
  }
  mean /= burst_length;
  double energy = 0.0;
  for (double& value : burst) {
    value -= mean;
    energy += value * value;
  }
  const double level = std::sqrt(energy / burst_length);
  for (double& value : burst) value /= level;

  const int pluck_delay =
      std::max(1, static_cast<int>(voice.pluck_position * period));
  const int length = static_cast<int>(mix.size()) - offset;
  std::vector<double> out(std::max(0, length), 0.0);
  double previous_in = 0.0;
  double previous_out = 0.0;
  for (int n = 0; n < length; ++n) {
    double excitation = n < burst_length ? burst[n] : 0.0;
    const int echo = n - pluck_delay;
    if (echo >= 0 && echo < burst_length) excitation -= burst[echo];
    const double a = n >= delay ? out[n - delay] : 0.0;
    const double b = n > delay ? out[n - delay - 1] : 0.0;
    const double filtered =
        loop_gain * ((1.0 - voice.damping) * a + voice.damping * b);
    const double tuned =
        allpass * filtered + previous_in - allpass * previous_out;
    previous_in = filtered;
    previous_out = tuned;
    out[n] = excitation + tuned;
    mix[offset + n] += out[n];
  }
}

// Mixes a resonant band-pass into the signal.
inline void add_resonance(std::vector<double>& mix, const Resonance& r) {
  const double w = 2.0 * kPi * r.frequency / kSampleRate;
  const double alpha = std::sin(w) / (2.0 * r.q);
  const double cosine = std::cos(w);
  const double a0 = 1.0 + alpha;
  double x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0;
  for (double& value : mix) {
    const double y =
        (alpha * (value - x2) + 2.0 * cosine * y1 - (1.0 - alpha) * y2) / a0;
    x2 = x1;
    x1 = value;
    y2 = y1;
    y1 = y;
    value += r.amount * y;
  }
}

// --- Electric guitar ---

struct Biquad {
  double b0, b1, b2, a1, a2;
  double z1 = 0.0, z2 = 0.0;

  double process(double x) {
    const double y = b0 * x + z1;
    z1 = b1 * x - a1 * y + z2;
    z2 = b2 * x - a2 * y;
    return y;
  }
};

// Filters after the "Audio EQ Cookbook" (Robert Bristow-Johnson).
inline Biquad low_pass(double frequency, double q, double rate = kSampleRate) {
  const double w = 2.0 * kPi * frequency / rate;
  const double alpha = std::sin(w) / (2.0 * q);
  const double c = std::cos(w);
  const double a0 = 1.0 + alpha;
  return {(1.0 - c) / 2.0 / a0, (1.0 - c) / a0, (1.0 - c) / 2.0 / a0,
      -2.0 * c / a0, (1.0 - alpha) / a0};
}

inline Biquad high_pass(double frequency, double q) {
  const double w = 2.0 * kPi * frequency / kSampleRate;
  const double alpha = std::sin(w) / (2.0 * q);
  const double c = std::cos(w);
  const double a0 = 1.0 + alpha;
  return {(1.0 + c) / 2.0 / a0, -(1.0 + c) / a0, (1.0 + c) / 2.0 / a0,
      -2.0 * c / a0, (1.0 - alpha) / a0};
}

inline Biquad peaking(double frequency, double q, double decibels) {
  const double w = 2.0 * kPi * frequency / kSampleRate;
  const double alpha = std::sin(w) / (2.0 * q);
  const double c = std::cos(w);
  const double amplitude = std::pow(10.0, decibels / 40.0);
  const double a0 = 1.0 + alpha / amplitude;
  return {(1.0 + alpha * amplitude) / a0, -2.0 * c / a0,
      (1.0 - alpha * amplitude) / a0, -2.0 * c / a0,
      (1.0 - alpha / amplitude) / a0};
}

inline void apply(std::vector<double>& signal, Biquad filter) {
  for (double& value : signal) value = filter.process(value);
}

inline double peak_of(const std::vector<double>& signal) {
  double peak = 0.0;
  for (double value : signal) peak = std::max(peak, std::fabs(value));
  return peak;
}

// Level between two points in time, in seconds.
inline double rms_of(const std::vector<double>& signal, double from, double to) {
  const size_t begin = static_cast<size_t>(from * kSampleRate);
  const size_t end =
      std::min(signal.size(), static_cast<size_t>(to * kSampleRate));
  if (begin >= end) return 0.0;
  double sum = 0.0;
  for (size_t i = begin; i < end; ++i) sum += signal[i] * signal[i];
  return std::sqrt(sum / (end - begin));
}

// Subtracts the signal delayed by `delay` samples. This is what picking a
// string at one point, or listening to it at one point, does to its overtones.
inline std::vector<double> comb(const std::vector<double>& in, double delay) {
  const size_t whole = static_cast<size_t>(delay);
  const double fraction = delay - whole;
  std::vector<double> out(in.size() + whole + 2, 0.0);
  for (size_t i = 0; i < in.size(); ++i) {
    out[i] += in[i];
    out[i + whole] -= (1.0 - fraction) * in[i];
    out[i + whole + 1] -= fraction * in[i];
  }
  return out;
}

// Adds `gain` times a Karplus-Strong loop driven by `excitation`.
inline void add_loop(
    std::vector<double>& out, const std::vector<double>& excitation,
    double frequency, double decay_seconds, double damping, double gain) {
  const double period = kSampleRate / frequency;
  const double remaining = period - damping;
  const size_t delay = static_cast<size_t>(std::floor(remaining - 0.3));
  const double fraction = remaining - delay;
  const double allpass = (1.0 - fraction) / (1.0 + fraction);
  const double loop_gain =
      std::pow(10.0, -3.0 * period / (kSampleRate * decay_seconds));
  std::vector<double> loop(out.size());
  double previous_in = 0.0;
  double previous_out = 0.0;
  for (size_t n = 0; n < loop.size(); ++n) {
    const double a = n >= delay ? loop[n - delay] : 0.0;
    const double b = n > delay ? loop[n - delay - 1] : 0.0;
    const double filtered = loop_gain * ((1.0 - damping) * a + damping * b);
    const double tuned =
        allpass * filtered + previous_in - allpass * previous_out;
    previous_in = filtered;
    previous_out = tuned;
    loop[n] = tuned + (n < excitation.size() ? excitation[n] : 0.0);
    out[n] += gain * loop[n];
  }
}

// Adds one electric guitar string, as its pickup hears it.
inline void add_electric_string(
    std::vector<double>& mix, int offset, int midi_note, unsigned seed) {
  const double frequency = 440.0 * std::pow(2.0, (midi_note - 69) / 12.0);
  const double period = kSampleRate / frequency;

  // Pick: a smooth pulse, low-passed so the overtones fall off as on a real
  // string, plus a little noise from the pick itself.
  std::vector<double> pick(static_cast<size_t>(period * 1.5), 0.0);
  const int pulse = static_cast<int>(0.0005 * kSampleRate);
  const double smoothing = 1.0 -
      std::exp(-2.0 * kPi * std::max(250.0, 1.5 * frequency) / kSampleRate);
  double low = 0.0;
  double mean = 0.0;
  for (size_t i = 0; i < pick.size(); ++i) {
    const double value = i <= static_cast<size_t>(pulse)
        ? 0.5 - 0.5 * std::cos(2.0 * kPi * i / pulse)
        : 0.0;
    low += smoothing * (value - low);
    pick[i] = low;
    mean += low;
  }
  mean /= pick.size();
  for (double& value : pick) value -= mean;
  const double noise_level = 0.04 * peak_of(pick);
  const size_t noise_length =
      std::min(pick.size(), static_cast<size_t>(0.003 * kSampleRate));
  std::mt19937 random(seed);
  low = 0.0;
  for (size_t i = 0; i < noise_length; ++i) {
    low += 0.5 * (random() / 2147483648.0 - 1.0 - low);
    pick[i] += noise_level * low;
  }
  const std::vector<double> excitation =
      comb(comb(pick, 0.14 * period), 0.22 * period);

  // A string swings in two directions that are never tuned exactly alike,
  // which gives the long tone its slow movement. Low strings ring longer.
  const double decay = std::clamp(9.0 - (midi_note - 40) * 0.17, 4.5, 9.0);
  std::vector<double> string(mix.size() - offset, 0.0);
  add_loop(string, excitation, frequency * 1.0003, decay, 0.22, 0.62);
  add_loop(string, excitation, frequency * 0.9997, decay * 0.6, 0.28, 0.38);
  apply(string, low_pass(3600, 1.7));  // resonance of the pickup
  apply(string, high_pass(60, 0.7));
  const double peak = peak_of(string);
  for (size_t i = 0; i < string.size(); ++i) mix[offset + i] += string[i] / peak;
}

// Evens out the level a little, like the sagging supply of a tube amplifier.
// Slow enough to let the pick through.
inline void compress(std::vector<double>& signal) {
  const double attack = 1.0 - std::exp(-1.0 / (0.012 * kSampleRate));
  const double release = 1.0 - std::exp(-1.0 / (0.15 * kSampleRate));
  double energy = 0.0;
  for (double& value : signal) {
    const double power = value * value;
    energy += (power > energy ? attack : release) * (power - energy);
    value *= std::pow(1.0 / (std::sqrt(energy) + 0.02), 0.3);
  }
}

// Soft clipping. Runs at four times the sample rate, because the new overtones
// would otherwise fold back as wrong notes.
inline void clip(std::vector<double>& signal, double gain, double bias) {
  constexpr int kFactor = 4;
  constexpr double kRate = kFactor * kSampleRate;
  Biquad up1 = low_pass(18000, 0.54, kRate), up2 = low_pass(18000, 1.31, kRate);
  Biquad down1 = up1, down2 = up2;
  const double rest = std::tanh(bias);
  for (double& value : signal) {
    const double in = value;
    for (int k = 0; k < kFactor; ++k) {
      const double x = up2.process(up1.process(k == 0 ? kFactor * in : 0.0));
      const double y = std::tanh(gain * x + bias) - rest;
      value = down2.process(down1.process(y));
    }
  }
}

inline void clean_amp(std::vector<double>& mix) {
  apply(mix, high_pass(85, 0.8));
  apply(mix, peaking(2400, 1.2, 2));
  apply(mix, low_pass(5500, 0.54));
  apply(mix, low_pass(5500, 1.31));
}

// Takes all strings at once, like a real amplifier: it is already driven by a
// single string, so more strings sound denser but not louder. The gain is low
// enough for the sound to become cleaner as the strings fade.
inline void crunch_amp(std::vector<double>& mix) {
  compress(mix);
  apply(mix, high_pass(120, 0.7));
  apply(mix, peaking(1000, 0.7, 3));
  clip(mix, 3.2, 0.3);
  apply(mix, high_pass(80, 0.7));
  clip(mix, 1.6, 0.15);
  apply(mix, high_pass(40, 0.7));
  // Speaker
  apply(mix, high_pass(80, 0.9));
  apply(mix, peaking(120, 1.0, 3));
  apply(mix, peaking(2800, 1.1, 3));
  apply(mix, low_pass(5000, 0.54));
  apply(mix, low_pass(5000, 1.31));
}

// Adds a small room: five early reflections, then a short diffuse tail.
inline void add_room(std::vector<double>& signal) {
  constexpr double kAmount = 0.2;
  constexpr double kDecaySeconds = 0.5;
  constexpr int kEarly[] = {311, 523, 797, 1103, 1511};
  constexpr double kEarlyGain[] = {0.7, -0.55, 0.45, -0.35, 0.3};
  constexpr int kDelay[] = {1423, 1777, 2137, 2557};

  std::vector<double> wet(signal.size(), 0.0);
  for (int j = 0; j < 5; ++j) {
    for (size_t i = kEarly[j]; i < signal.size(); ++i) {
      wet[i] += kEarlyGain[j] * signal[i - kEarly[j]];
    }
  }

  std::vector<double> line[4];
  double low[4] = {}, gain[4];
  int position[4] = {};
  for (int j = 0; j < 4; ++j) {
    line[j].assign(kDelay[j], 0.0);
    gain[j] = std::pow(10.0, -3.0 * kDelay[j] / (kSampleRate * kDecaySeconds));
  }
  for (double& value : wet) {
    double out[4];
    double sum = 0.0;
    for (int j = 0; j < 4; ++j) {
      low[j] += 0.45 * (line[j][position[j]] - low[j]);
      out[j] = gain[j] * low[j];
      sum += out[j];
    }
    for (int j = 0; j < 4; ++j) {
      line[j][position[j]] = 0.5 * value + out[j] - 0.5 * sum;
      position[j] = (position[j] + 1) % kDelay[j];
    }
    value = 0.6 * value + out[0] - out[1] + out[2] - out[3];
  }
  apply(wet, high_pass(180, 0.7));

  const double wet_level = rms_of(wet, 0.2, 2.0);
  if (wet_level <= 0.0) return;
  const double scale = kAmount * rms_of(signal, 0.2, 2.0) / wet_level;
  for (size_t i = 0; i < signal.size(); ++i) signal[i] += scale * wet[i];
}

// Lets the sound die away from `start` seconds on: `decibels` evenly over the
// rest, and smoothly down to zero at the very end.
inline void die_away(std::vector<double>& signal, double start, double decibels) {
  const size_t begin = static_cast<size_t>(start * kSampleRate);
  for (size_t i = begin; i < signal.size(); ++i) {
    const double progress =
        static_cast<double>(i - begin) / (signal.size() - begin);
    signal[i] *= std::pow(10.0, -decibels * progress / 20.0) *
        (0.5 + 0.5 * std::cos(kPi * progress * progress * progress));
  }
}

// --- Output ---

inline uint8_t* write_le(uint8_t* out, uint32_t value, int bytes) {
  for (int i = 0; i < bytes; ++i) *out++ = (value >> (8 * i)) & 0xFF;
  return out;
}

inline uint8_t* write_tag(uint8_t* out, const char* tag) {
  for (int i = 0; i < 4; ++i) *out++ = static_cast<uint8_t>(tag[i]);
  return out;
}

// Fades the last `fade_seconds` out, so cutting off the ringing strings does
// not click, and writes the WAV file.
inline void write_wav(
    const std::vector<double>& mix, double scale, double fade_seconds,
    uint8_t* out) {
  const int count = static_cast<int>(mix.size());
  out = write_tag(out, "RIFF");
  out = write_le(out, 36 + count * 2, 4);
  out = write_tag(out, "WAVE");
  out = write_tag(out, "fmt ");
  out = write_le(out, 16, 4);
  out = write_le(out, 1, 2);  // PCM
  out = write_le(out, 1, 2);  // mono
  out = write_le(out, kSampleRate, 4);
  out = write_le(out, kSampleRate * 2, 4);
  out = write_le(out, 2, 2);
  out = write_le(out, 16, 2);
  out = write_tag(out, "data");
  out = write_le(out, count * 2, 4);

  const int fade = static_cast<int>(fade_seconds * kSampleRate);
  for (int i = 0; i < count; ++i) {
    double value = mix[i] * scale;
    if (i > count - fade) value *= static_cast<double>(count - i) / fade;
    const auto sample = static_cast<int16_t>(std::lround(value));
    out = write_le(out, static_cast<uint16_t>(sample), 2);
  }
}

inline void render_electric_wav(
    const std::vector<int>& midi_notes, Amp amp, double interval,
    uint8_t* out) {
  std::vector<double> mix(
      sample_count(electric_voice(), midi_notes.size(), interval), 0.0);
  for (size_t i = 0; i < midi_notes.size(); ++i) {
    const int offset = static_cast<int>(i * interval * kSampleRate);
    add_electric_string(mix, offset, midi_notes[i], 11 + static_cast<unsigned>(i));
  }
  const double last_string = (midi_notes.size() - 1) * interval;
  const bool crunch = amp == Amp::kCrunch;
  if (crunch) {
    crunch_amp(mix);
  } else {
    clean_amp(mix);
  }
  add_room(mix);
  // A crunch sound decays slowly by itself.
  if (crunch) {
    die_away(mix, last_string + 0.8, 9);
  } else {
    die_away(mix, last_string + 2.0, 3);
  }

  // By level, not by peak: the crunch sound has hardly any peaks and would be
  // far too loud otherwise. The quiet end does not count.
  const double level = rms_of(mix, 0.0, last_string + 2.55);
  const double peak = peak_of(mix);
  const double scale = peak > 0.0
      ? std::min((crunch ? 0.16 : 0.10) / level, 0.89 / peak)
      : 0.0;
  write_wav(mix, scale * 32767.0, 0.5, out);
}

// Writes wav_size() bytes to `out`. Expects at least one note.
inline void render_wav(
    const std::vector<int>& midi_notes, const Voice& voice, double interval,
    uint8_t* out) {
  std::vector<double> mix(
      sample_count(voice, midi_notes.size(), interval), 0.0);
  for (size_t i = 0; i < midi_notes.size(); ++i) {
    const int offset = static_cast<int>(i * interval * kSampleRate);
    add_string(mix, offset, midi_notes[i], voice, 11 + static_cast<unsigned>(i));
  }
  for (const Resonance& r : voice.body) add_resonance(mix, r);
  const double peak = peak_of(mix);
  write_wav(mix, peak > 0.0 ? 0.89 * 32767.0 / peak : 0.0, 0.3, out);
}

}  // namespace chord_synth

#endif  // CHORD_DIAGRAMS_CHORD_SYNTH_H_
