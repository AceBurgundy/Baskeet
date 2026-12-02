/**
 * Baskeet — Master Documentation Registry.
 * Central grouping point for the dashboard landing page, global footer, and all navigation categories.
 * @type {Object}
 */
const documentationData = {
  dashboard_path: "data/dashboard.js",
  footer_path: "data/footer.js",
  category_groups: [
    {
      category_name: "Get Started",
      navigation_item_paths: [
        "data/navigation-items/overview-and-tenets.js",
        "data/navigation-items/installation-and-setup.js",
        "data/navigation-items/quickstart-and-usage.js"
      ]
    },
    {
      category_name: "Core Features",
      navigation_item_paths: [
        "data/navigation-items/video-playback-and-trimming.js",
        "data/navigation-items/two-box-overlay-engine.js",
        "data/navigation-items/batch-export-and-persistence.js"
      ]
    },
    {
      category_name: "Architecture & Platforms",
      navigation_item_paths: [
        "data/navigation-items/ffmpeg-pipeline-and-transitions.js",
        "data/navigation-items/platform-support-windows-ios.js"
      ]
    },
    {
      category_name: "API Reference",
      navigation_item_paths: [
        "data/navigation-items/state-and-models-api.js",
        "data/navigation-items/services-api-reference.js"
      ]
    }
  ]
};

export default documentationData;
