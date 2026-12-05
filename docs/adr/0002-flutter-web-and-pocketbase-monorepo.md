---
status: accepted
---

# Flutter Web Frontend and PocketBase Backend in a Monorepo

We chose Flutter Web (`app/`) paired with PocketBase (`backend/`) in a single monorepo. Flutter Web delivers a mobile-first PWA experience at the supermarket checkout without App Store or Play Store publishing overhead, while PocketBase provides auth, file storage for receipt photos, realtime SSE updates, and SQLite in a single lightweight binary that later packages cleanly for the team's Kubernetes cluster.
