// Renders chord audio outside of the page's main thread.
// Receives {id, chord, position, instrument, sound, interval} and answers with
// {id, wav}, a Blob or null for unknown chords, or with {id, error}.
importScripts('chord_diagrams.js');

const loading = ChordDiagramsModule();

onmessage = async ({data}) => {
  try {
    const module = await loading;
    const text = new TextEncoder().encode(data.chord);
    const chord = module._malloc(text.length + 1);
    module.HEAPU8.set(text, chord);
    module.HEAPU8[chord + text.length] = 0;
    const render = (buffer, capacity) => module._chord_diagrams_render_wav(
        chord, data.position, data.instrument, data.sound, data.interval,
        buffer, capacity);

    const size = render(0, 0);
    let wav = null;
    if (size > 0) {
      const buffer = module._malloc(size);
      render(buffer, size);
      // Read HEAPU8 only now: growing the memory replaces it.
      wav = new Blob(
          [module.HEAPU8.slice(buffer, buffer + size)], {type: 'audio/wav'});
      module._free(buffer);
    }
    module._free(chord);
    postMessage({id: data.id, wav});
  } catch (error) {
    postMessage({id: data.id, error: String(error)});
  }
};
