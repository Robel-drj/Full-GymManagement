import { Router } from "express";

export const musicRouter = Router();

const genreQueries = new Map([
  ["phonk", "phonk gym workout mix"],
  ["electronic", "electronic EDM workout mix"],
  ["rnb", "R&B workout playlist"],
  ["rap", "hip hop rap gym workout mix"],
  ["other", "gym workout music mix"],
]);

const cache = new Map();
const lastRefreshIds = new Map();
const cacheDurationMs = 60 * 60 * 1000;

musicRouter.get("/", async (req, res) => {
  const genre = req.query.genre;
  const query = genreQueries.get(genre);

  if (!query) {
    return res.status(400).json({
      message: "Choose a supported music genre.",
    });
  }

  const refresh = req.query.refresh === "true";
  const pageToken = req.query.pageToken;

  if (
    pageToken !== undefined &&
    (typeof pageToken !== "string" || pageToken.length > 1024)
  ) {
    return res.status(400).json({
      message: "Invalid music page token.",
    });
  }

  const cacheKey = JSON.stringify([genre, pageToken ?? ""]);
  const cached = cache.get(cacheKey);

  if (!refresh && cached && cached.expiresAt > Date.now()) {
    return res.json(cached.data);
  }

  const apiKey = process.env.YOUTUBE_API_KEY;

  if (!apiKey) {
    return res.status(503).json({
      message: "YouTube API key is missing.",
    });
  }

  const url = new URL("https://www.googleapis.com/youtube/v3/search");

  url.search = new URLSearchParams({
    key: apiKey,
    part: "snippet",
    type: "video",
    videoCategoryId: "10",
    videoEmbeddable: "true",
    maxResults: "50",
    order: "relevance",
    q: query,
  }).toString();

  if (pageToken) {
    url.searchParams.set("pageToken", pageToken);
  }

  try {
    const response = await fetch(url, {
      signal: AbortSignal.timeout(15000),
    });

    const result = await response.json();

    if (!response.ok) {
      console.error("YouTube search failed:", result.error);
      return res.status(502).json({
        message: "YouTube could not load workout music.",
      });
    }

    let videos = result.items.map(({ id, snippet }) => ({
      videoId: id.videoId,
      title: snippet.title,
      channelTitle: snippet.channelTitle,
      thumbnailUrl: snippet.thumbnails?.medium?.url ?? null,
    }));

    // Randomize the music selection on every refresh.
    // Display a different selection when the user refreshes.
    if (refresh && !pageToken) {
      const previousIds = new Set(lastRefreshIds.get(genre) ?? []);

      // Prefer tracks that were not in the previous selection.
      let newVideos = videos.filter((video) => !previousIds.has(video.videoId));

      // If there aren't enough new tracks, use the full available pool.
      if (newVideos.length < 12) {
        newVideos = [...videos];
      }

      // Shuffle the available tracks.
      for (let i = newVideos.length - 1; i > 0; i--) {
        const j = Math.floor(Math.random() * (i + 1));
        [newVideos[i], newVideos[j]] = [newVideos[j], newVideos[i]];
      }

      videos = newVideos.slice(0, 12);

      // Remember this selection for the next refresh.
      lastRefreshIds.set(
        genre,
        videos.map((video) => video.videoId),
      );
    } else {
      videos = videos.slice(0, 12);
    }

    const data = {
      genre,
      videos,
      nextPageToken: result.nextPageToken ?? null,
    };

    if (cache.size >= 100) {
      cache.delete(cache.keys().next().value);
    }

    // Save the refreshed selection for subsequent normal requests.
    cache.set(cacheKey, {
      data,
      expiresAt: Date.now() + cacheDurationMs,
    });

    return res.json(data);
  } catch (error) {
    console.error("Music loading error:", error);

    return res.status(502).json({
      message: "Could not connect to YouTube.",
    });
  }
});
