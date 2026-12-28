// Grows fur away from the page, so that nothing stutters meanwhile.
import { grow } from './body.js';
onmessage = ({ data: [key, stage, coat, detail] }) => { const f = grow(stage, coat, detail); postMessage({ key, stage, coat, ...f }, [f.hair.buffer, f.skin.buffer]); };
