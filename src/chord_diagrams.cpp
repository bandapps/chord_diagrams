#include "chord_diagrams.h"

#include "chord_synth.h"

#include <algorithm>
#include <array>
#include <cctype>
#include <cstdarg>
#include <cstdio>
#include <cstring>
#include <mutex>
#include <string>
#include <unordered_map>
#include <vector>

namespace {

#include "embedded_font.inc"

static const std::string kFontStyleBlock =
    std::string("<defs><style>@font-face{font-family:'ChordFont';"
    "src:url(data:font/woff2;base64,") + kEmbeddedFontBase64 +
    ")format('woff2')}</style></defs>";

// --- Instrument enum ---

enum Instrument { kGuitar = 0, kUkulele = 1 };

static Instrument clamp_instrument(int32_t value) {
  if (value == kUkulele) return kUkulele;
  return kGuitar;
}

// --- Data structures ---

struct Barre {
  int fret = -1;
  int from_string = -1;
  int to_string = -1;
};

struct Voicing {
  std::vector<int> frets;
  std::vector<int> fingers;
  std::vector<Barre> barres;
  int string_count = 6;
  int base_fret = 1;
  bool is_open_shape = false;
  bool capo = false;
};

struct FingerPoint {
  int fret = -1;
  int string_index = -1;
};

struct ChordPositionData {
  int base_fret;
  const char* frets;
  const char* fingers;
  const char* barres;
  bool capo;
};

// --- Catalogs ---

#include "chord_diagrams_catalog_guitar.inc"
#include "chord_diagrams_catalog_ukulele.inc"

// --- Settings ---

struct RenderSettings {
  std::string background_color = "#FFFFFF";
  std::string grid_color = "#444444";
  std::string dot_color = "#444444";
  std::string dot_stroke_color = "#444444";
  std::string finger_text_color = "#FFFFFF";
  std::string muted_color = "#444444";
  std::string fret_number_color = "#444444";
  std::string tuning_color = "#444444";
  std::string title_color = "#444444";
  std::string highlight_color = "#FF8800";
  bool hide_title = false;
  bool hide_tuning = false;
};

static std::mutex g_mutex;
static RenderSettings g_render_settings;
static std::unordered_map<std::string, std::string> g_svg_cache;
static std::unordered_map<std::string, std::string> g_suffixes_cache;
static std::unordered_map<std::string, std::string> g_midi_notes_cache;
static const size_t kMaxCacheSize = 2048;

// --- Helpers ---

static std::string trim_ascii(const char* value) {
  if (value == nullptr) return "";
  std::string text(value);
  auto begin = text.begin();
  while (begin != text.end() &&
      std::isspace(static_cast<unsigned char>(*begin))) {
    ++begin;
  }
  auto end = text.end();
  while (end != begin &&
      std::isspace(static_cast<unsigned char>(*(end - 1)))) {
    --end;
  }
  return std::string(begin, end);
}

static int note_pc(const std::string& root) {
  if (root == "C") return 0;
  if (root == "C#") return 1;
  if (root == "Db") return 1;
  if (root == "D") return 2;
  if (root == "D#") return 3;
  if (root == "Eb") return 3;
  if (root == "E") return 4;
  if (root == "F") return 5;
  if (root == "F#") return 6;
  if (root == "Gb") return 6;
  if (root == "G") return 7;
  if (root == "G#") return 8;
  if (root == "Ab") return 8;
  if (root == "A") return 9;
  if (root == "A#") return 10;
  if (root == "Bb") return 10;
  if (root == "B") return 11;
  return -1;
}

static bool is_fret_char(char value) {
  return (value >= '0' && value <= '9') || value == 'x' || value == 'X';
}

static int parse_fret_char(char value) {
  if (value == 'x' || value == 'X') return -1;
  return value - '0';
}

// --- Finger inference ---

static bool barres_contain_fret(const std::vector<Barre>& barres, int fret) {
  for (const auto& barre : barres) {
    if (barre.fret == fret) return true;
  }
  return false;
}

static std::vector<int> infer_fingers(
    const std::vector<int>& frets,
    const std::vector<Barre>& barres) {
  const int n = static_cast<int>(frets.size());
  std::vector<int> fingers(n, 0);

  for (const auto& barre : barres) {
    for (int i = barre.from_string; i <= barre.to_string; ++i) {
      fingers[i] = 1;
    }
  }

  std::vector<FingerPoint> points;
  for (int i = 0; i < n; ++i) {
    const int fret = frets[i];
    if (fret <= 0 || barres_contain_fret(barres, fret) || fingers[i] != 0) {
      continue;
    }
    points.push_back(FingerPoint{.fret = fret, .string_index = i});
  }

  std::sort(points.begin(), points.end(),
      [](const FingerPoint& a, const FingerPoint& b) {
        if (a.fret != b.fret) return a.fret < b.fret;
        return a.string_index < b.string_index;
      });

  int next_finger = barres.empty() ? 1 : 2;
  for (const auto& point : points) {
    fingers[point.string_index] = std::min(4, next_finger);
    if (next_finger < 4) ++next_finger;
  }
  return fingers;
}

// --- Parsing ---

static bool parse_position_text(
    const ChordPositionData& position,
    int string_count,
    Voicing& out_voicing) {
  if (position.frets == nullptr ||
      static_cast<int>(std::strlen(position.frets)) != string_count) {
    return false;
  }

  Voicing voicing{};
  voicing.string_count = string_count;
  voicing.base_fret = std::max(1, position.base_fret);
  voicing.is_open_shape = false;
  voicing.capo = position.capo;
  voicing.frets.resize(string_count);
  voicing.fingers.resize(string_count, 0);

  for (int i = 0; i < string_count; ++i) {
    const char c = position.frets[i];
    if (!is_fret_char(c)) return false;
    const int relative = parse_fret_char(c);
    if (relative < 0) {
      voicing.frets[i] = -1;
    } else if (relative == 0) {
      voicing.frets[i] = 0;
      voicing.is_open_shape = true;
    } else {
      voicing.frets[i] = voicing.base_fret + relative - 1;
    }
  }

  // Parse fingers first (needed for finger-aware barre spanning).
  if (position.fingers != nullptr &&
      static_cast<int>(std::strlen(position.fingers)) == string_count) {
    for (int i = 0; i < string_count; ++i) {
      const char c = position.fingers[i];
      voicing.fingers[i] = (c >= '0' && c <= '4') ? (c - '0') : 0;
    }
  }

  const bool has_finger_data = std::any_of(
      voicing.fingers.begin(), voicing.fingers.end(), [](int f) { return f > 0; });

  voicing.barres.clear();
  if (position.barres != nullptr && *position.barres != '\0') {
    std::string barres_text(position.barres);
    size_t start = 0;
    while (start < barres_text.size()) {
      const size_t comma = barres_text.find(',', start);
      const std::string token = barres_text.substr(
          start,
          comma == std::string::npos ? std::string::npos : comma - start);
      if (!token.empty()) {
        const int relative_barre = std::atoi(token.c_str());
        if (relative_barre > 0) {
          Barre barre{};
          barre.fret = voicing.base_fret + relative_barre - 1;
          if (has_finger_data) {
            // Span the barre only across strings with the same finger.
            int barre_finger = -1;
            for (int i = 0; i < string_count; ++i) {
              if (voicing.frets[i] == barre.fret && voicing.fingers[i] > 0) {
                barre_finger = voicing.fingers[i];
                break;
              }
            }
            for (int i = 0; i < string_count; ++i) {
              if (voicing.frets[i] == barre.fret && voicing.fingers[i] == barre_finger) {
                if (barre.from_string < 0) barre.from_string = i;
                barre.to_string = i;
              }
            }
          } else {
            // No finger data: span across all strings with this fret.
            for (int i = 0; i < string_count; ++i) {
              if (voicing.frets[i] == barre.fret) {
                if (barre.from_string < 0) barre.from_string = i;
                barre.to_string = i;
              }
            }
          }
          if (barre.from_string >= 0 && barre.to_string >= barre.from_string) {
            voicing.barres.push_back(barre);
          }
        }
      }
      if (comma == std::string::npos) break;
      start = comma + 1;
    }
  }

  if (!has_finger_data) {
    voicing.fingers = infer_fingers(voicing.frets, voicing.barres);
  }

  out_voicing = voicing;
  return true;
}

static bool parse_simple_chord(
    const std::string& chord_label,
    std::string& out_root,
    std::string& out_suffix) {
  out_root.clear();
  out_suffix.clear();
  if (chord_label.empty()) return false;

  size_t root_len = 1;
  if (chord_label.size() >= 2 &&
      (chord_label[1] == 'b' || chord_label[1] == '#')) {
    root_len = 2;
  }

  out_root = chord_label.substr(0, root_len);
  out_suffix = chord_label.substr(root_len);
  return note_pc(out_root) >= 0;
}

// --- Catalog ---

static const std::unordered_map<std::string, std::vector<ChordPositionData>>&
raw_catalog(Instrument instrument) {
  if (instrument == kUkulele) return kChordPositions_Ukulele;
  return kChordPositions_Guitar;
}

static int string_count_for(Instrument instrument) {
  return instrument == kUkulele ? 4 : 6;
}

struct InstrumentCatalog {
  std::unordered_map<std::string, std::vector<Voicing>> parsed;
};

static const InstrumentCatalog& chord_catalog(Instrument instrument) {
  static const auto kGuitarCatalog = [] {
    InstrumentCatalog cat;
    for (const auto& entry : kChordPositions_Guitar) {
      std::vector<Voicing> voicings;
      for (const auto& pos : entry.second) {
        Voicing v{};
        if (parse_position_text(pos, 6, v)) voicings.push_back(v);
      }
      if (!voicings.empty()) cat.parsed.emplace(entry.first, std::move(voicings));
    }
    return cat;
  }();

  static const auto kUkuleleCatalog = [] {
    InstrumentCatalog cat;
    for (const auto& entry : kChordPositions_Ukulele) {
      std::vector<Voicing> voicings;
      for (const auto& pos : entry.second) {
        Voicing v{};
        if (parse_position_text(pos, 4, v)) voicings.push_back(v);
      }
      if (!voicings.empty()) cat.parsed.emplace(entry.first, std::move(voicings));
    }
    return cat;
  }();

  return instrument == kUkulele ? kUkuleleCatalog : kGuitarCatalog;
}

// --- Enharmonic ---

static std::string enharmonic_root(const std::string& root) {
  if (root == "C#") return "Db";
  if (root == "Db") return "C#";
  if (root == "D#") return "Eb";
  if (root == "Eb") return "D#";
  if (root == "F#") return "Gb";
  if (root == "Gb") return "F#";
  if (root == "G#") return "Ab";
  if (root == "Ab") return "G#";
  if (root == "A#") return "Bb";
  if (root == "Bb") return "A#";
  return "";
}

static std::vector<Voicing> candidates_for_label(
    const std::string& root,
    const std::string& suffix,
    Instrument instrument) {
  const auto& cat = chord_catalog(instrument);
  const auto it = cat.parsed.find(root + suffix);
  if (it != cat.parsed.end()) return it->second;
  const std::string alt = enharmonic_root(root);
  if (alt.empty()) return {};
  const auto alt_it = cat.parsed.find(alt + suffix);
  return alt_it == cat.parsed.end() ? std::vector<Voicing>{} : alt_it->second;
}

// --- SVG rendering ---

static std::string display_title(const std::string& label) {
  std::string root, suffix;
  if (!parse_simple_chord(label, root, suffix)) return label;
  if (suffix == "m") return root + "m";
  return root + suffix;
}

static int start_fret(const Voicing& voicing) {
  return voicing.base_fret;
}

static int relative_fret(const Voicing& voicing, int absolute_fret) {
  if (absolute_fret <= 0) return absolute_fret;
  return absolute_fret - start_fret(voicing) + 1;
}

static int render_fret_index(const Voicing& voicing, int absolute_fret) {
  return std::clamp(relative_fret(voicing, absolute_fret), 0, 4);
}

static bool is_barre_string(const Voicing& voicing, int string_index) {
  for (const auto& b : voicing.barres) {
    if (string_index >= b.from_string && string_index <= b.to_string &&
        voicing.frets[string_index] == b.fret) return true;
  }
  return false;
}

static void svg_appendf(std::string& out, const char* format, ...) {
  char buffer[512];
  va_list args;
  va_start(args, format);
  vsnprintf(buffer, sizeof(buffer), format, args);
  va_end(args);
  // Normalize locale-dependent decimal commas to '.' for valid SVG output.
  // Only replaces commas between digits to avoid mangling text content.
  for (char* p = buffer; p[0] && p[1]; ++p) {
    if (p[0] == ',' && p > buffer && (p[-1] >= '0' && p[-1] <= '9') && (p[1] >= '0' && p[1] <= '9')) {
      p[0] = '.';
    }
  }
  out += buffer;
}

static const char** tuning_for(Instrument instrument) {
  static const char* kGuitarTuning[] = {"E2", "A2", "D3", "G3", "B3", "E4"};
  static const char* kUkuleleTuning[] = {"G4", "C4", "E4", "A4"};
  return instrument == kUkulele ? kUkuleleTuning : kGuitarTuning;
}

static std::string render_svg(
    const std::string& label,
    const Voicing& voicing,
    Instrument instrument) {
  const int strings = voicing.string_count;
  const int frets_on_chord = 4;
  const int base_fret = std::max(1, voicing.base_fret);
  const std::string title = display_title(label);
  const double neck_width = (strings - 1) * 10.0;
  const double viewbox_width = neck_width + 30.0;
  const double title_x = viewbox_width / 2.0;
  const char** tuning = tuning_for(instrument);

  // Compute string positions (right to left: highest string at x=0)
  std::vector<double> positions_string(strings);
  for (int i = 0; i < strings; ++i) {
    positions_string[i] = neck_width - i * 10.0;
  }

  // Fret Y positions (fixed, independent of string count)
  static const std::array<double, 6> positions_fret = {-4, 6.5, 18, 30, 42, 54};
  static const std::array<double, 5> positions_finger = {-3, 8, 19.5, 31.5, 43.5};

  // Fret X positions for barre rects
  std::vector<double> fret_x_position(strings);
  for (int i = 0; i < strings; ++i) {
    fret_x_position[i] = i * 10.0;
  }

  auto get_string_position = [&](int string_number) {
    return positions_string[string_number - 1];
  };

  auto get_fret_label_x = [&]() {
    return base_fret > 9 ? -12.0 : -10.0;
  };

  const auto& s = g_render_settings;
  const int neck_y = s.hide_title ? 9 : 19;
  const int svg_h = 78 - (s.hide_title ? 10 : 0) - (s.hide_tuning ? 8 : 0);

  std::string out;
  out.reserve(4096 + kFontStyleBlock.size());
  svg_appendf(out,
      "<svg width=\"100%%\" xmlns=\"http://www.w3.org/2000/svg\" "
      "preserveAspectRatio=\"xMinYMin meet\" viewBox=\"0 0 %.0f %d\">",
      viewbox_width, svg_h);
  out += kFontStyleBlock;
  svg_appendf(out,
      "<rect x=\"0\" y=\"0\" width=\"%.0f\" height=\"%d\" fill=\"%s\"/>",
      viewbox_width, svg_h, s.background_color.c_str());

  if (!s.hide_title) {
    svg_appendf(out,
        "<text x=\"%.1f\" y=\"8\" text-anchor=\"middle\" fill=\"%s\" "
        "font-family=\"ChordFont, Verdana, sans-serif\" font-size=\"5.5\">%s</text>",
        title_x, s.title_color.c_str(), title.c_str());
  }

  const double g_translate_x = (viewbox_width - neck_width) / 2.0;
  svg_appendf(out, "<g transform=\"translate(%.0f, %d)\">", g_translate_x, neck_y);

  // Neck grid
  std::string neck_path;
  for (int pos = 0; pos <= frets_on_chord; ++pos) {
    svg_appendf(neck_path, "M 0 %d H %.0f ", 12 * pos, neck_width);
  }
  for (int pos = 0; pos < strings; ++pos) {
    svg_appendf(neck_path, "M %d 0 V 48 ", pos * 10);
  }
  svg_appendf(out,
      "<path stroke=\"%s\" stroke-width=\"0.25\" stroke-linecap=\"square\" "
      "stroke-linejoin=\"square\" d=\"%s\"/>",
      s.grid_color.c_str(), neck_path.c_str());

  // Nut or fret label
  if (base_fret == 1) {
    svg_appendf(out,
        "<path stroke=\"%s\" stroke-width=\"2\" stroke-linecap=\"round\" "
        "stroke-linejoin=\"round\" d=\"M 0 0 H %.0f\"/>",
        s.grid_color.c_str(), neck_width);
  } else {
    svg_appendf(out,
        "<text font-size=\"3.5\" fill=\"%s\" font-family=\"ChordFont, Verdana, sans-serif\" "
        "x=\"%.1f\" y=\"8\">%dfr</text>",
        s.fret_number_color.c_str(), get_fret_label_x(), base_fret);
  }

  // Tuning labels
  if (!s.hide_tuning) {
    for (int i = 0; i < strings; ++i) {
      svg_appendf(out,
          "<text font-size=\"4.2\" fill=\"%s\" font-family=\"ChordFont, Verdana, sans-serif\" "
          "text-anchor=\"middle\" x=\"%d\" y=\"53\">%s</text>",
          s.tuning_color.c_str(), i * 10, tuning[i]);
    }
  }

  // Barres
  for (size_t barre_index = 0; barre_index < voicing.barres.size(); ++barre_index) {
    const auto& barre = voicing.barres[barre_index];
    const int rel_barre = render_fret_index(voicing, barre.fret);
    const double barre_y =
        rel_barre == 1 ? 2.35 : rel_barre == 2 ? 13.9 : rel_barre == 3 ? 26.0 : 38.0;

    if (barre_index == 0 && voicing.capo) {
      svg_appendf(out,
          "<g><g transform=\"translate(0, %.1f)\">"
          "<path d=\"M 0 0 m -4 0 a 4 4 0 1 1 8 0\" fill=\"%s\" "
          "fill-opacity=\"0.2\" transform=\"rotate(-90)\"/></g>"
          "<rect fill=\"%s\" x=\"0\" y=\"%.2f\" width=\"%.0f\" "
          "fill-opacity=\"0.2\" height=\"8.25\"/>"
          "<g transform=\"translate(%.0f, %.1f)\">"
          "<path d=\"M 0 0 m -4 0 a 4 4 0 1 1 8 0\" fill=\"%s\" "
          "fill-opacity=\"0.2\" transform=\"rotate(90)\"/></g></g>",
          positions_fret[rel_barre], s.dot_color.c_str(),
          s.dot_color.c_str(), barre_y, neck_width,
          neck_width, positions_fret[rel_barre], s.dot_color.c_str());
    }

    const int string1 = barre.from_string;
    const int string2 = barre.to_string;
    for (int i = string1; i <= string2; ++i) {
      if (voicing.frets[i] != barre.fret) continue;
      svg_appendf(out,
          "<circle stroke-width=\"0.25\" stroke=\"%s\" fill=\"%s\" "
          "cx=\"%.1f\" cy=\"%.1f\" r=\"4\"/>",
          s.dot_stroke_color.c_str(), s.dot_color.c_str(),
          get_string_position(strings - i), positions_fret[rel_barre]);
    }

    if (string1 >= 0 && string2 >= string1) {
      svg_appendf(out,
          "<rect fill=\"%s\" x=\"%.1f\" y=\"%.2f\" width=\"%.1f\" height=\"8.25\"/>",
          s.dot_color.c_str(), fret_x_position[string1], barre_y,
          (string2 - string1) * 10.0);
      const int finger = voicing.fingers[string1];
      if (finger > 0) {
        for (int i = string1; i <= string2; ++i) {
          if (voicing.frets[i] != barre.fret) continue;
          svg_appendf(out,
              "<text font-size=\"3pt\" font-family=\"ChordFont, Verdana, sans-serif\" "
              "text-anchor=\"middle\" fill=\"%s\" x=\"%.1f\" y=\"%.1f\">%d</text>",
              s.finger_text_color.c_str(),
              get_string_position(strings - i),
              positions_finger[rel_barre], finger);
        }
      }
    }
  }

  // Individual dots
  for (int i = 0; i < strings; ++i) {
    const int fret = voicing.frets[i];
    if (fret < 0) {
      svg_appendf(out,
          "<text font-size=\"9.8\" fill=\"%s\" font-family=\"ChordFont, Verdana, sans-serif\" "
          "text-anchor=\"middle\" x=\"%.1f\" y=\"-2\">x</text>",
          s.muted_color.c_str(), get_string_position(strings - i));
      continue;
    }

    if (is_barre_string(voicing, i)) continue;

    const int rel = fret == 0 ? 0 : render_fret_index(voicing, fret);
    svg_appendf(out,
        "<circle stroke-width=\"0.25\" stroke=\"%s\" fill=\"%s\" "
        "cx=\"%.1f\" cy=\"%.1f\" r=\"%d\"/>",
        s.dot_stroke_color.c_str(),
        fret == 0 ? "transparent" : s.dot_color.c_str(),
        get_string_position(strings - i), positions_fret[rel],
        fret == 0 ? 2 : 4);

    const int finger = voicing.fingers[i];
    if (fret > 0 && finger > 0) {
      svg_appendf(out,
          "<text font-size=\"3pt\" font-family=\"ChordFont, Verdana, sans-serif\" "
          "text-anchor=\"middle\" fill=\"%s\" x=\"%.1f\" y=\"%.1f\">%d</text>",
          s.finger_text_color.c_str(),
          get_string_position(strings - i), positions_finger[rel], finger);
    }
  }

  out += "</g></svg>";
  return out;
}

// --- SVG rendering (horizontal) ---
//
// Separate renderer for the horizontal layout so the vertical output above
// stays untouched. Frets run left to right (nut on the left), strings run
// top to bottom with the first string (guitar high E, ukulele A) on top,
// as in tablature.
// Geometry is the vertical layout rotated: vertical (x, y) maps to
// horizontal (y, neck_width - x). Text is not rotated, only repositioned.

static std::string render_svg_horizontal(
    const std::string& label,
    const Voicing& voicing,
    Instrument instrument) {
  const int strings = voicing.string_count;
  const int frets_on_chord = 4;
  const int base_fret = std::max(1, voicing.base_fret);
  const std::string title = display_title(label);
  const double neck_width = (strings - 1) * 10.0;  // string span (y axis)
  const double neck_length = frets_on_chord * 12.0;  // fret span (x axis)
  const char** tuning = tuning_for(instrument);

  // Same fret table as the vertical layout, now along the x axis.
  static const std::array<double, 6> positions_fret = {-4, 6.5, 18, 30, 42, 54};

  // y of string index i (index 0 = guitar low E / ukulele G, at the bottom).
  auto string_y = [&](int string_index) {
    return neck_width - string_index * 10.0;
  };

  const auto& s = g_render_settings;
  // Left margin holds the open/muted markers (around x=-4) and, unless
  // hidden, the tuning labels right-aligned at x=-10.5.
  const int neck_x = s.hide_tuning ? 8 : 18;
  // Top margin holds the title; dots and capo caps reach 4 above string 0.
  const int neck_y = s.hide_title ? 6 : 16;
  const double svg_w = neck_x + neck_length + 4;
  // Bottom margin holds dots/capo caps (4) and the fret label below.
  const double svg_h = neck_y + neck_width + 10;

  std::string out;
  out.reserve(4096 + kFontStyleBlock.size());
  svg_appendf(out,
      "<svg width=\"100%%\" xmlns=\"http://www.w3.org/2000/svg\" "
      "preserveAspectRatio=\"xMinYMin meet\" viewBox=\"0 0 %.0f %.0f\">",
      svg_w, svg_h);
  out += kFontStyleBlock;
  svg_appendf(out,
      "<rect x=\"0\" y=\"0\" width=\"%.0f\" height=\"%.0f\" fill=\"%s\"/>",
      svg_w, svg_h, s.background_color.c_str());

  if (!s.hide_title) {
    svg_appendf(out,
        "<text x=\"%.1f\" y=\"8\" text-anchor=\"middle\" fill=\"%s\" "
        "font-family=\"ChordFont, Verdana, sans-serif\" font-size=\"5.5\">%s</text>",
        neck_x + neck_length / 2.0, s.title_color.c_str(), title.c_str());
  }

  svg_appendf(out, "<g transform=\"translate(%d, %d)\">", neck_x, neck_y);

  // Neck grid: fret lines are vertical, strings are horizontal.
  std::string neck_path;
  for (int pos = 0; pos <= frets_on_chord; ++pos) {
    svg_appendf(neck_path, "M %d 0 V %.0f ", 12 * pos, neck_width);
  }
  for (int pos = 0; pos < strings; ++pos) {
    svg_appendf(neck_path, "M 0 %d H %.0f ", pos * 10, neck_length);
  }
  svg_appendf(out,
      "<path stroke=\"%s\" stroke-width=\"0.25\" stroke-linecap=\"square\" "
      "stroke-linejoin=\"square\" d=\"%s\"/>",
      s.grid_color.c_str(), neck_path.c_str());

  // Nut or fret label (below the first fret column).
  if (base_fret == 1) {
    svg_appendf(out,
        "<path stroke=\"%s\" stroke-width=\"2\" stroke-linecap=\"round\" "
        "stroke-linejoin=\"round\" d=\"M 0 0 V %.0f\"/>",
        s.grid_color.c_str(), neck_width);
  } else {
    svg_appendf(out,
        "<text font-size=\"3.5\" fill=\"%s\" font-family=\"ChordFont, Verdana, sans-serif\" "
        "text-anchor=\"middle\" x=\"6\" y=\"%.1f\">%dfr</text>",
        s.fret_number_color.c_str(), neck_width + 8.5, base_fret);
  }

  // Tuning labels (left of the open/muted markers).
  if (!s.hide_tuning) {
    for (int i = 0; i < strings; ++i) {
      svg_appendf(out,
          "<text font-size=\"4.2\" fill=\"%s\" font-family=\"ChordFont, Verdana, sans-serif\" "
          "text-anchor=\"end\" x=\"-10.5\" y=\"%.1f\">%s</text>",
          s.tuning_color.c_str(), string_y(i) + 1.5, tuning[i]);
    }
  }

  // Barres
  for (size_t barre_index = 0; barre_index < voicing.barres.size(); ++barre_index) {
    const auto& barre = voicing.barres[barre_index];
    const int rel_barre = render_fret_index(voicing, barre.fret);
    const double barre_x =
        rel_barre == 1 ? 2.35 : rel_barre == 2 ? 13.9 : rel_barre == 3 ? 26.0 : 38.0;

    if (barre_index == 0 && voicing.capo) {
      svg_appendf(out,
          "<g><g transform=\"translate(%.1f, 0)\">"
          "<path d=\"M 0 0 m -4 0 a 4 4 0 1 1 8 0\" fill=\"%s\" "
          "fill-opacity=\"0.2\"/></g>"
          "<rect fill=\"%s\" x=\"%.2f\" y=\"0\" width=\"8.25\" "
          "fill-opacity=\"0.2\" height=\"%.0f\"/>"
          "<g transform=\"translate(%.1f, %.0f)\">"
          "<path d=\"M 0 0 m -4 0 a 4 4 0 1 1 8 0\" fill=\"%s\" "
          "fill-opacity=\"0.2\" transform=\"rotate(180)\"/></g></g>",
          positions_fret[rel_barre], s.dot_color.c_str(),
          s.dot_color.c_str(), barre_x, neck_width,
          positions_fret[rel_barre], neck_width, s.dot_color.c_str());
    }

    const int string1 = barre.from_string;
    const int string2 = barre.to_string;
    for (int i = string1; i <= string2; ++i) {
      if (voicing.frets[i] != barre.fret) continue;
      svg_appendf(out,
          "<circle stroke-width=\"0.25\" stroke=\"%s\" fill=\"%s\" "
          "cx=\"%.1f\" cy=\"%.1f\" r=\"4\"/>",
          s.dot_stroke_color.c_str(), s.dot_color.c_str(),
          positions_fret[rel_barre], string_y(i));
    }

    if (string1 >= 0 && string2 >= string1) {
      svg_appendf(out,
          "<rect fill=\"%s\" x=\"%.2f\" y=\"%.1f\" width=\"8.25\" height=\"%.1f\"/>",
          s.dot_color.c_str(), barre_x, string_y(string2),
          (string2 - string1) * 10.0);
      const int finger = voicing.fingers[string1];
      if (finger > 0) {
        for (int i = string1; i <= string2; ++i) {
          if (voicing.frets[i] != barre.fret) continue;
          svg_appendf(out,
              "<text font-size=\"3pt\" font-family=\"ChordFont, Verdana, sans-serif\" "
              "text-anchor=\"middle\" fill=\"%s\" x=\"%.1f\" y=\"%.1f\">%d</text>",
              s.finger_text_color.c_str(),
              positions_fret[rel_barre], string_y(i) + 1.5, finger);
        }
      }
    }
  }

  // Individual dots
  for (int i = 0; i < strings; ++i) {
    const int fret = voicing.frets[i];
    if (fret < 0) {
      svg_appendf(out,
          "<text font-size=\"9.8\" fill=\"%s\" font-family=\"ChordFont, Verdana, sans-serif\" "
          "text-anchor=\"middle\" x=\"-5\" y=\"%.1f\">x</text>",
          s.muted_color.c_str(), string_y(i) + 2.6);
      continue;
    }

    if (is_barre_string(voicing, i)) continue;

    const int rel = fret == 0 ? 0 : render_fret_index(voicing, fret);
    svg_appendf(out,
        "<circle stroke-width=\"0.25\" stroke=\"%s\" fill=\"%s\" "
        "cx=\"%.1f\" cy=\"%.1f\" r=\"%d\"/>",
        s.dot_stroke_color.c_str(),
        fret == 0 ? "transparent" : s.dot_color.c_str(),
        positions_fret[rel], string_y(i),
        fret == 0 ? 2 : 4);

    const int finger = voicing.fingers[i];
    if (fret > 0 && finger > 0) {
      svg_appendf(out,
          "<text font-size=\"3pt\" font-family=\"ChordFont, Verdana, sans-serif\" "
          "text-anchor=\"middle\" fill=\"%s\" x=\"%.1f\" y=\"%.1f\">%d</text>",
          s.finger_text_color.c_str(),
          positions_fret[rel], string_y(i) + 1.5, finger);
    }
  }

  out += "</g></svg>";
  return out;
}

// --- Settings ---

// Settings changes clear the SVG cache so stale entries are freed immediately.
// This is safe because Dart copies the string via toDartString()
// before the mutex is released.

static void settings_set_number_internal(const std::string& key, double value) {
  if (key == "hideTitle") g_render_settings.hide_title = value != 0.0;
  else if (key == "hideTuning") g_render_settings.hide_tuning = value != 0.0;
  g_svg_cache.clear();
}

static void settings_set_color_internal(
    const std::string& key,
    const std::string& value) {
  if (key == "backgroundColor") g_render_settings.background_color = value;
  else if (key == "gridColor") g_render_settings.grid_color = value;
  else if (key == "dotColor") g_render_settings.dot_color = value;
  else if (key == "dotStrokeColor") g_render_settings.dot_stroke_color = value;
  else if (key == "fingerTextColor") g_render_settings.finger_text_color = value;
  else if (key == "mutedColor") g_render_settings.muted_color = value;
  else if (key == "fretNumberColor") g_render_settings.fret_number_color = value;
  else if (key == "tuningColor") g_render_settings.tuning_color = value;
  else if (key == "titleColor") g_render_settings.title_color = value;
  else if (key == "highlightColor") g_render_settings.highlight_color = value;
  g_svg_cache.clear();
}

// --- Audio ---

static bool voicing_for(
    const std::string& label, int32_t position, Instrument instrument,
    Voicing& out_voicing) {
  std::string root, suffix;
  if (position < 0 || !parse_simple_chord(label, root, suffix)) return false;
  const auto candidates = candidates_for_label(root, suffix, instrument);
  if (position >= static_cast<int32_t>(candidates.size())) return false;
  out_voicing = candidates[position];
  return true;
}

// MIDI note per string, -1 for muted strings.
static std::vector<int> midi_notes_for(
    const Voicing& voicing, Instrument instrument) {
  // Same tuning as tuning_for(), as MIDI note numbers.
  static const std::array<int, 6> kGuitarOpen = {40, 45, 50, 55, 59, 64};
  static const std::array<int, 4> kUkuleleOpen = {67, 60, 64, 69};
  const int* open =
      instrument == kUkulele ? kUkuleleOpen.data() : kGuitarOpen.data();

  std::vector<int> notes;
  for (int i = 0; i < voicing.string_count; ++i) {
    const int fret = voicing.frets[i];
    notes.push_back(fret < 0 ? -1 : open[i] + fret);
  }
  return notes;
}

// Overlay for the playing string. Uses the geometry of render_svg() and
// render_svg_horizontal(); an integration test compares the positions.
static std::string render_highlight_svg(
    const Voicing& voicing, bool horizontal, int string_index) {
  static const std::array<double, 5> positions_fret = {-4, 6.5, 18, 30, 42};
  static const std::array<double, 5> positions_finger = {-3, 8, 19.5, 31.5, 43.5};
  const auto& s = g_render_settings;
  const char* color = s.highlight_color.c_str();
  const double neck_width = (voicing.string_count - 1) * 10.0;
  const int fret = voicing.frets[string_index];
  const int rel = fret == 0 ? 0 : render_fret_index(voicing, fret);

  int width, height, neck_x, neck_y;
  double x, y, text_x, text_y;
  std::string line;
  if (horizontal) {
    neck_x = s.hide_tuning ? 8 : 18;
    neck_y = s.hide_title ? 6 : 16;
    width = neck_x + 48 + 4;
    height = neck_y + static_cast<int>(neck_width) + 10;
    x = text_x = positions_fret[rel];
    y = neck_width - string_index * 10.0;
    text_y = y + 1.5;
    svg_appendf(line, "M 0 %.0f H 48", y);
  } else {
    neck_x = 15;
    neck_y = s.hide_title ? 9 : 19;
    width = static_cast<int>(neck_width) + 30;
    height = 78 - (s.hide_title ? 10 : 0) - (s.hide_tuning ? 8 : 0);
    x = text_x = string_index * 10.0;
    y = positions_fret[rel];
    text_y = positions_finger[rel];
    svg_appendf(line, "M %.0f 0 V 48", x);
  }

  std::string out;
  svg_appendf(out,
      "<svg width=\"100%%\" xmlns=\"http://www.w3.org/2000/svg\" "
      "preserveAspectRatio=\"xMinYMin meet\" viewBox=\"0 0 %d %d\">"
      "<g transform=\"translate(%d, %d)\">",
      width, height, neck_x, neck_y);
  svg_appendf(out,
      "<path stroke=\"%s\" stroke-width=\"0.7\" stroke-linecap=\"round\" "
      "d=\"%s\"/>",
      color, line.c_str());
  svg_appendf(out,
      "<circle stroke-width=\"0.25\" stroke=\"%s\" fill=\"%s\" "
      "cx=\"%.1f\" cy=\"%.1f\" r=\"%d\"/>",
      color, color, x, y, fret == 0 ? 2 : 4);
  const int finger = voicing.fingers[string_index];
  if (fret > 0 && finger > 0) {
    svg_appendf(out,
        "<text font-size=\"3pt\" font-family=\"ChordFont, Verdana, sans-serif\" "
        "text-anchor=\"middle\" fill=\"%s\" x=\"%.1f\" y=\"%.1f\">%d</text>",
        s.finger_text_color.c_str(), text_x, text_y, finger);
  }
  out += "</g></svg>";
  return out;
}

}  // namespace

// --- v2 API (with instrument) ---

const char* chord_diagrams_get_diagram_svg_v2(
    const char* chord_label, int32_t position, int32_t instrument) {
  std::lock_guard<std::mutex> lock(g_mutex);
  const Instrument inst = clamp_instrument(instrument);
  const std::string trimmed = trim_ascii(chord_label);
  std::string root, suffix;
  if (position < 0 || !parse_simple_chord(trimmed, root, suffix)) return "";

  const auto candidates = candidates_for_label(root, suffix, inst);
  if (position >= static_cast<int32_t>(candidates.size())) return "";

  const std::string cache_key =
      std::to_string(inst) + "#" + trimmed + "#" + std::to_string(position);

  const auto cached = g_svg_cache.find(cache_key);
  if (cached != g_svg_cache.end()) return cached->second.c_str();

  auto svg = render_svg(trimmed, candidates[position], inst);
  if (g_svg_cache.size() >= kMaxCacheSize) {
    g_svg_cache.clear();
  }
  const auto inserted = g_svg_cache.emplace(cache_key, std::move(svg));
  return inserted.first->second.c_str();
}

// --- Horizontal layout ---

const char* chord_diagrams_get_diagram_horizontal_svg(
    const char* chord_label, int32_t position, int32_t instrument) {
  std::lock_guard<std::mutex> lock(g_mutex);
  const Instrument inst = clamp_instrument(instrument);
  const std::string trimmed = trim_ascii(chord_label);
  std::string root, suffix;
  if (position < 0 || !parse_simple_chord(trimmed, root, suffix)) return "";

  const auto candidates = candidates_for_label(root, suffix, inst);
  if (position >= static_cast<int32_t>(candidates.size())) return "";

  // "h#" prefix keeps horizontal entries apart from the vertical ones,
  // whose keys start with the instrument digit.
  const std::string cache_key = "h#" + std::to_string(inst) + "#" + trimmed +
                                "#" + std::to_string(position);

  const auto cached = g_svg_cache.find(cache_key);
  if (cached != g_svg_cache.end()) return cached->second.c_str();

  auto svg = render_svg_horizontal(trimmed, candidates[position], inst);
  if (g_svg_cache.size() >= kMaxCacheSize) {
    g_svg_cache.clear();
  }
  const auto inserted = g_svg_cache.emplace(cache_key, std::move(svg));
  return inserted.first->second.c_str();
}

int32_t chord_diagrams_get_position_count_v2(
    const char* chord_label, int32_t instrument) {
  const Instrument inst = clamp_instrument(instrument);
  const std::string trimmed = trim_ascii(chord_label);
  std::string root, suffix;
  if (!parse_simple_chord(trimmed, root, suffix)) return 0;
  return static_cast<int32_t>(candidates_for_label(root, suffix, inst).size());
}

const char* chord_diagrams_get_notes_v2(int32_t instrument) {
  // Same 12 chromatic notes for all instruments.
  (void)instrument;
  static const char* notes = "C\nC#\nD\nEb\nE\nF\nF#\nG\nAb\nA\nBb\nB";
  return notes;
}

const char* chord_diagrams_get_suffixes_v2(const char* note, int32_t instrument) {
  std::lock_guard<std::mutex> lock(g_mutex);
  const Instrument inst = clamp_instrument(instrument);
  const std::string trimmed = trim_ascii(note);
  if (trimmed.empty()) return "";

  const std::string cache_key = trimmed + "#" + std::to_string(inst);
  const auto cached = g_suffixes_cache.find(cache_key);
  if (cached != g_suffixes_cache.end()) return cached->second.c_str();

  const auto& cat = chord_catalog(inst);
  const std::string alt = enharmonic_root(trimmed);

  std::vector<std::string> suffixes;
  for (const auto& entry : cat.parsed) {
    std::string entry_root, entry_suffix;
    if (!parse_simple_chord(entry.first, entry_root, entry_suffix)) continue;
    if (entry_root == trimmed || entry_root == alt) {
      suffixes.push_back(entry_suffix);
    }
  }

  // Sort by musical relevance: common chords first, then by category.
  auto suffix_rank = [](const std::string& s) -> int {
    // Major/minor basics
    if (s.empty()) return 0;       // major
    if (s == "m") return 1;        // minor
    // Common 7ths
    if (s == "7") return 10;
    if (s == "m7") return 11;
    if (s == "maj7") return 12;
    // 6ths
    if (s == "6") return 13;
    if (s == "m6") return 14;
    // Common extensions
    if (s == "sus2") return 20;
    if (s == "sus4") return 21;
    if (s == "add9") return 22;
    if (s == "dim") return 23;
    if (s == "aug") return 24;
    if (s == "9") return 30;
    if (s == "m9") return 31;
    if (s == "maj9") return 32;
    // Less common
    if (s == "dim7") return 40;
    if (s == "7sus4") return 41;
    if (s == "69") return 42;
    if (s == "m69") return 43;
    if (s == "7b5") return 44;
    if (s == "7b9") return 45;
    if (s == "7#9") return 46;
    if (s == "aug7") return 47;
    if (s == "aug9") return 48;
    if (s == "m7b5") return 49;
    if (s == "9b5") return 50;
    if (s == "9#11") return 51;
    if (s == "alt") return 52;
    // Extended
    if (s == "11") return 60;
    if (s == "m11") return 61;
    if (s == "maj11") return 62;
    if (s == "13") return 63;
    if (s == "maj13") return 64;
    // Maj variations
    if (s == "maj7#5") return 70;
    if (s == "maj7b5") return 71;
    if (s == "madd9") return 72;
    // Minor-maj
    if (s == "mmaj7") return 80;
    if (s == "mmaj7b5") return 81;
    if (s == "mmaj9") return 82;
    if (s == "mmaj11") return 83;
    // Slash chords last
    if (s.size() >= 2 && s[0] == '/' ) return 200;
    if (s.size() >= 3 && s[0] == 'm' && s[1] == '/') return 201;
    return 100; // anything else
  };

  std::sort(suffixes.begin(), suffixes.end(),
      [&suffix_rank](const std::string& a, const std::string& b) {
        const int ra = suffix_rank(a);
        const int rb = suffix_rank(b);
        if (ra != rb) return ra < rb;
        return a < b;
      });

  std::string result;
  for (size_t i = 0; i < suffixes.size(); ++i) {
    if (i > 0) result += '\n';
    result += suffixes[i];
  }
  const auto inserted = g_suffixes_cache.emplace(cache_key, std::move(result));
  return inserted.first->second.c_str();
}

// --- Audio ---

const char* chord_diagrams_get_midi_notes(
    const char* chord_label, int32_t position, int32_t instrument) {
  std::lock_guard<std::mutex> lock(g_mutex);
  const Instrument inst = clamp_instrument(instrument);
  const std::string trimmed = trim_ascii(chord_label);
  Voicing voicing;
  if (!voicing_for(trimmed, position, inst, voicing)) return "";

  std::string result;
  for (int note : midi_notes_for(voicing, inst)) {
    if (!result.empty()) result += '\n';
    result += std::to_string(note);
  }
  const std::string cache_key =
      std::to_string(inst) + "#" + trimmed + "#" + std::to_string(position);
  return g_midi_notes_cache.emplace(cache_key, std::move(result))
      .first->second.c_str();
}

int32_t chord_diagrams_render_wav(
    const char* chord_label, int32_t position, int32_t instrument,
    int32_t sound, int32_t interval_ms, uint8_t* buffer, int32_t capacity) {
  const Instrument inst = clamp_instrument(instrument);
  Voicing voicing;
  if (!voicing_for(trim_ascii(chord_label), position, inst, voicing)) return 0;
  std::vector<int> notes = midi_notes_for(voicing, inst);
  notes.erase(std::remove(notes.begin(), notes.end(), -1), notes.end());
  if (notes.empty()) return 0;

  const chord_synth::Amp amp = inst == kUkulele ? chord_synth::Amp::kNone
      : sound == 1 ? chord_synth::Amp::kClean
      : sound == 2 ? chord_synth::Amp::kCrunch
                   : chord_synth::Amp::kNone;
  const chord_synth::Voice& voice = inst == kUkulele
      ? chord_synth::ukulele_voice()
      : amp == chord_synth::Amp::kNone ? chord_synth::guitar_voice()
                                       : chord_synth::electric_voice();
  const double interval = std::clamp<int32_t>(interval_ms, 0, 2000) / 1000.0;
  const int32_t size = chord_synth::wav_size(voice, notes.size(), interval);
  if (buffer != nullptr && capacity >= size) {
    if (amp == chord_synth::Amp::kNone) {
      chord_synth::render_wav(notes, voice, interval, buffer);
    } else {
      chord_synth::render_electric_wav(notes, amp, interval, buffer);
    }
  }
  return size;
}

const char* chord_diagrams_get_highlight_svg(
    const char* chord_label, int32_t position, int32_t instrument,
    int32_t horizontal, int32_t string_index) {
  std::lock_guard<std::mutex> lock(g_mutex);
  Voicing voicing;
  if (!voicing_for(trim_ascii(chord_label), position,
          clamp_instrument(instrument), voicing) ||
      string_index < 0 || string_index >= voicing.string_count ||
      voicing.frets[string_index] < 0) {
    return "";
  }
  static std::string svg;
  svg = render_highlight_svg(voicing, horizontal != 0, string_index);
  return svg.c_str();
}

// --- Original API (guitar defaults) ---

const char* chord_diagrams_get_diagram_svg(const char* chord_label, int32_t position) {
  return chord_diagrams_get_diagram_svg_v2(chord_label, position, kGuitar);
}

int32_t chord_diagrams_get_position_count(const char* chord_label) {
  return chord_diagrams_get_position_count_v2(chord_label, kGuitar);
}

const char* chord_diagrams_get_notes(void) {
  return chord_diagrams_get_notes_v2(kGuitar);
}

const char* chord_diagrams_get_suffixes(const char* note) {
  return chord_diagrams_get_suffixes_v2(note, kGuitar);
}

// --- Settings ---

void chord_diagrams_settings_reset(void) {
  std::lock_guard<std::mutex> lock(g_mutex);
  g_render_settings = RenderSettings{};
  g_svg_cache.clear();
}

void chord_diagrams_settings_set_number(const char* key, double value) {
  std::lock_guard<std::mutex> lock(g_mutex);
  settings_set_number_internal(trim_ascii(key), value);
}

void chord_diagrams_settings_set_color(const char* key, const char* value) {
  std::lock_guard<std::mutex> lock(g_mutex);
  const std::string trimmed_key = trim_ascii(key);
  const std::string trimmed_value = trim_ascii(value);
  if (trimmed_key.empty() || trimmed_value.empty()) return;
  settings_set_color_internal(trimmed_key, trimmed_value);
}
