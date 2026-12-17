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
// every pass. Two or three resonances per instrument imitate the body.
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

inline uint8_t* write_le(uint8_t* out, uint32_t value, int bytes) {
  for (int i = 0; i < bytes; ++i) *out++ = (value >> (8 * i)) & 0xFF;
  return out;
}

inline uint8_t* write_tag(uint8_t* out, const char* tag) {
  for (int i = 0; i < 4; ++i) *out++ = static_cast<uint8_t>(tag[i]);
  return out;
}

// Writes wav_size() bytes to `out`. Expects at least one note.
inline void render_wav(
    const std::vector<int>& midi_notes, const Voice& voice, double interval,
    uint8_t* out) {
  const int count = sample_count(voice, midi_notes.size(), interval);
  std::vector<double> mix(count, 0.0);
  for (size_t i = 0; i < midi_notes.size(); ++i) {
    const int offset = static_cast<int>(i * interval * kSampleRate);
    add_string(mix, offset, midi_notes[i], voice, 11 + static_cast<unsigned>(i));
  }
  for (const Resonance& r : voice.body) add_resonance(mix, r);

  double peak = 0.0;
  for (double value : mix) peak = std::max(peak, std::fabs(value));
  const double scale = peak > 0.0 ? 0.89 * 32767.0 / peak : 0.0;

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

  // Fade the end out so cutting off the ringing strings does not click.
  const int fade = static_cast<int>(0.3 * kSampleRate);
  for (int i = 0; i < count; ++i) {
    double value = mix[i] * scale;
    if (i > count - fade) value *= static_cast<double>(count - i) / fade;
    const auto sample = static_cast<int16_t>(std::lround(value));
    out = write_le(out, static_cast<uint16_t>(sample), 2);
  }
}

}  // namespace chord_synth

#endif  // CHORD_DIAGRAMS_CHORD_SYNTH_H_
