# Evanescent

Remember the occasions that matter and find a gift that feels like them.

Evanescent is Team 5’s Cornell AppDev Hack Challenge iPhone app for planning gifts and celebrations.

## What you can do

- See the next occasion on Home and track birthdays, dates, and yearly traditions in Celebrate. Browse the shared holiday calendar.
- Save optional interests and gift hints on your friend card.
- Search for friends, send and accept invites, and see a friend’s wishlist.
- Add and remove items on your own wishlist, or reserve an item from a friend’s list.
- Request gift ideas for a connected friend using their gift preferences and the occasion. Ask for another round to see more distinct ideas.

## Screenshots

[Home](docs/screenshots/home.png) · [Celebrate](docs/screenshots/celebrate.png)

## Project requirements

- **Navigation** uses SwiftUI tabs and navigation stacks.
- **Scrolling** uses a list in Celebrate and a scroll view on Home.
- **Networking** connects the SwiftUI client to Flask for sign-in, profiles, occasions, friends, and wishlists.

## Run locally

1. Follow the [backend setup](https://github.com/AppDevTeam5/giftApp-backend) and start the Flask app.
2. Open `hackchallenge_frontend/hackchallenge_frontend.xcodeproj` in Xcode.
3. Select the `hackchallenge_frontend` scheme and an iPhone simulator running iOS 26.4 or later.
4. In the scheme’s **Run → Arguments → Environment Variables**, set `GIFT_API_URL` to the backend base URL. The default for local development is `http://localhost:8000`.
5. Run the app and sign in with a backend test account. Gift suggestions require the backend’s model service to be configured.

[Backend repository](https://github.com/AppDevTeam5/giftApp-backend)
