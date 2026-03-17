import type { NextConfig } from "next";
import path from "path";

const nextConfig: NextConfig = {
  // Serve Flutter's build/web output as static files at the root
  async rewrites() {
    return [
      {
        source: "/:path((?!api/).*)",
        destination: "/:path*",
      },
    ];
  },

  async headers() {
    return [
      {
        source: "/(.*)",
        headers: [
          { key: "Cross-Origin-Embedder-Policy", value: "require-corp" },
          { key: "Cross-Origin-Opener-Policy", value: "same-origin" },
        ],
      },
    ];
  },
};

export default nextConfig;
