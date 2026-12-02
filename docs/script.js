import { Root, setBasePath } from "./Component.js";
import { App } from "./components/pages/app/templates/app.js";
import { initializeTheme } from "./common/scripts/theme-manager.js";
import { initializeViewportScaling } from "./common/scripts/viewport-scaler.js";
import documentationData from "./data/data.js";

initializeTheme();
initializeViewportScaling();

// Resolve base path dynamically so relative assets & scripts load identically
// on both localhost ("/") and GitHub Pages ("/Baskeet-Batch-Video-Trimming-and-Labelling/").
const resolvedBasePath = new URL("./", import.meta.url).pathname;
setBasePath(resolvedBasePath);

new Root({
  destination: class extends App {
    constructor() {
      super({ documentationData });
    }
  },
  path: resolvedBasePath
}).render();
