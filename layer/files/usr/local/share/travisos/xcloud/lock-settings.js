// Runs just before Better xCloud on every load of the Xbox page, so these
// three always win over anything changed in its settings screen.
(() => {
  const KEY = "BetterXcloud";
  let settings = {};
  try { settings = JSON.parse(localStorage.getItem(KEY)) || {}; } catch (e) { /* start clean */ }
  settings["stream.video.resolution"] = "720p";
  settings["stream.video.codecProfile"] = "low"; // H.264 baseline: the least work to unpack
  settings["stream.video.maxBitrate"] = 4096000; // about 4 Mbps
  localStorage.setItem(KEY, JSON.stringify(settings));
})();
