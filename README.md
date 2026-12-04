# Evanescent

Remember the occasions that matter and find a gift that feels like them.

Evanescent is Team 5’s Cornell AppDev Hack Challenge iPhone app for planning gifts and celebrations.

## What you can do

- See upcoming occasions on Home. In Celebrate, browse a month calendar with birthdays, shared holidays, and personal dates, or switch to the agenda.
- Save optional interests and gift hints on your friend card.
- Search for friends, send and accept invites, and see a friend’s wishlist.
- Add and remove items on your own wishlist, or reserve an item from a friend’s list.
- Open an occasion in Celebrate, pick a friend, and get gift ideas with the occasion filled in. Optionally choose a gift style, size, or spending limit. Exact matches to their wishlist get a **From their wishlist** badge.
- Ask for another round to see more ideas.

## Screenshots

[Home](docs/screenshots/home.png) · [Celebrate](docs/screenshots/celebrate.png) · [Gift questionnaire](docs/screenshots/gift-questionnaire.png)

## Project requirements

- **Navigation** uses SwiftUI tabs and navigation stacks.
- **Lists and grids** show the month calendar and agenda in Celebrate.
- **Networking** connects SwiftUI to Flask for accounts, profiles, occasions, friends, wishlists, and gift suggestions.

## Run the hosted demo

1. Open `hackchallenge_frontend/hackchallenge_frontend.xcodeproj` in Xcode.
2. Select the `hackchallenge_frontend` scheme and an iPhone simulator running iOS 26.4 or later.
3. In **Product → Scheme → Edit Scheme → Run → Arguments → Environment Variables**, set `GIFT_API_URL` to `https://evanescent.34-173-227-17.sslip.io`.
4. Run the app and choose **Register** or **Sign in**. To try the full gift flow, use two demo accounts. Stop and run the app again to switch accounts. Add a wish on one account, then send and accept a request through **Friends**.
5. In **Celebrate**, open an occasion, pick your friend, and tap **Find gift ideas**. The questionnaire is optional.

## Run locally

1. Follow the [backend setup](https://github.com/AppDevTeam5/giftApp-backend) and start the Flask app.
2. Open `hackchallenge_frontend/hackchallenge_frontend.xcodeproj` in Xcode.
3. Select the `hackchallenge_frontend` scheme and an iPhone simulator running iOS 26.4 or later.
4. In the scheme’s **Run → Arguments → Environment Variables**, set `GIFT_API_URL` to the backend base URL. The default for local development is `http://localhost:8000`.
5. Run the app and sign in with a backend test account. Gift suggestions require the backend’s model service to be configured.

[Backend repository](https://github.com/AppDevTeam5/giftApp-backend)
