import { v2 as cloudinary } from "cloudinary";
import multer from "multer";

const receiveFile = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: 15 * 1024 * 1024, files: 1, fields: 3 },
}).single("media");

const resourceTypes = new Map([
  ["image/jpeg", "image"],
  ["image/png", "image"],
  ["image/webp", "image"],
  ["video/mp4", "video"],
  ["video/quicktime", "video"],
]);

export function receiveTrainingMedia(req, res, next) {
  receiveFile(req, res, (error) => {
    if (error?.code === "LIMIT_FILE_SIZE") {
      return res.status(413).json({ message: "Choose a file up to 15 MB." });
    }
    if (error) {
      return res.status(400).json({ message: "Upload one photo or video." });
    }
    if (req.file && !resourceTypes.has(req.file.mimetype)) {
      return res.status(415).json({
        message: "Choose a JPG, PNG, WebP, MP4, or MOV file.",
      });
    }

    next();
  });
}

export function uploadTrainingMedia(file) {
  const {
    CLOUDINARY_CLOUD_NAME: cloud_name,
    CLOUDINARY_API_KEY: api_key,
    CLOUDINARY_API_SECRET: api_secret,
  } = process.env;

  if (!cloud_name || !api_key || !api_secret) {
    throw new Error("Cloudinary configuration is missing.");
  }

  cloudinary.config({ cloud_name, api_key, api_secret, secure: true });

  const resourceType = resourceTypes.get(file.mimetype);
  const allowedFormats =
    resourceType === "image" ? ["jpg", "jpeg", "png", "webp"] : ["mp4", "mov"];

  return new Promise((resolve, reject) => {
    cloudinary.uploader
      .upload_stream(
        {
          folder: "peakfit/training-posts",
          resource_type: resourceType,
          allowed_formats: allowedFormats,
        },
        (error, result) => {
          if (error || !result?.secure_url) {
            return reject(
              new Error(
                `Cloudinary upload failed (${error?.http_code ?? "no URL"}).`,
              ),
            );
          }

          resolve({
            url: result.secure_url,
            publicId: result.public_id,
            resourceType,
          });
        },
      )
      .end(file.buffer);
  });
}

export async function removeTrainingMedia(asset) {
  await cloudinary.uploader.destroy(asset.publicId, {
    resource_type: asset.resourceType,
  });
}
