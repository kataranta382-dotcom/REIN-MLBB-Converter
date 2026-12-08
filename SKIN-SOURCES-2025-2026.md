# 2025–2026 skin source references

These are research/reference pages gathered for the REIN skin catalogue. They are Sfile landing pages, not direct ZIP URLs. The app's automatic package downloader accepts direct HTTPS `.zip` or `.unity3d` URLs only, so these pages are recorded here as references and are not wired as downloadable package URLs.

## 2026

- Beatrix Prime / FMVP variants — https://sfile.co/hcg1Vh4UV0Z
- Julian HxH / Meowkin Tracker variants — https://sfile.co/T8un654tbpr
- Granger M7 variants — https://sfile.co/KIZ7NJuOtZW (Default), https://sfile.co/NS1DVP6tAWO (Elite), https://sfile.co/tljM7q8cwfn (Basic), https://sfile.co/R6UHQ82Xwvp (Lightborn)
- Clint M2 Revamp variants — https://sfile.co/DcfiYHyRxv9 (Starlight), https://sfile.co/pYW59n3jS1w (Summer), https://sfile.co/SZkfmSyCDXY (Season)
- Kimmy Collector variants — https://sfile.co/RS8XimYp95M

## 2025

- Fanny Aspirants — https://sfile.co/7T6kSbsqIwO
- Saber Legend Revamp — https://sfile.co/f76u80QnIPd
- Granger Collector V2 — https://sfile.co/238uO1bIbSN
- Benedetta Soul Vessel — https://sfile.co/UFyg4FP9ihi
- Kagura Annual — https://sfile.co/234SaBWxPa1
- Selena Zenith — https://sfile.co/2SPBEVCYUV (Default), https://sfile.co/6l3XthMv7iq (Basic)
- Ling Collector Basic Logo — Sfile listing reference recorded in research; exact page URL needs confirmation.
- Ruby Aspirants Golden Month Crescent — Sfile listing reference recorded in research; exact page URL needs confirmation.
- Guinevere Aspirants Special Sakura — Sfile listing reference recorded in research; exact page URL needs confirmation.

## Catalogue integration notes

- The existing `ios/Sources/REINSkinCatalogData.swift` contains 2,188 entries with unique IDs at the time of this update.
- The app uses MLBBDex live skin artwork as a preview fallback when a package entry has no explicit `imageURL`.
- Do not use an Sfile landing-page URL as a package URL: it would download an HTML page, not the ZIP archive.
- Keep Basic, Default, Elite, Special, Epic, Starlight, Collector, Legend, Season, and other source slots distinct. Do not infer an original slot from a replacement package name.
