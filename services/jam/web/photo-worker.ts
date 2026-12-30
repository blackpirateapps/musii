import { preparePhoto } from './photo-process';

self.onmessage = async (event: MessageEvent<File>) => {
  try {
    self.postMessage({ photo: await preparePhoto(event.data) });
  } catch (error) {
    self.postMessage({ error: error instanceof Error ? error.message : 'Could not prepare this photo.' });
  }
};
