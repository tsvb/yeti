# Checking the copy to a real phone

The Mac runner tests both ends over real encrypted connections on one machine. These steps cover what it cannot:
Bonjour between two devices, the camera, permission prompts, locking the phone, and real Wi-Fi. About 15 minutes.

You need the Mac app and the iPhone app from the same build, both on the same Wi-Fi, and a few shows on the Mac.

1. **Pair.** Mac: open the phone copying screen and show the code. iPhone: scan it. Allow the camera and the local network
   when asked. Both should name each other within a few seconds, and the code should disappear from the Mac.
2. **Copy.** Choose two shows on the Mac. The phone starts by itself and shows progress. Play one when it lands.
3. **Play while locked.** Start a copied show, lock the phone, and listen past a song change.
4. **Interrupt.** Choose a third, large show. Halfway through: lock the phone for two minutes, then unlock and open the
   app. It should carry on from where it stopped, not from the beginning. Do the same by quitting the Mac app, and by
   switching Wi-Fi off and on.
5. **Remove.** Delete a show on the phone. It should be unchecked on the Mac and not come back. Uncheck another on the
   Mac; it should leave the phone. The files on the Mac must all still be there.
6. **Typed code.** Forget the phone on the Mac. Pair again, typing the code this time.
7. **Forget.** Forget the phone on the Mac while the phone app is open. The phone should say it needs pairing again.
8. **Refuse permission.** iPhone Settings, Privacy & Security, Local Network: switch the app off, then open it. It should
   say what is wrong and where to fix it.

Optional: airplane mode with Wi-Fi switched back on shows that no internet or phone plan is needed.

If something fails, note the step, the words on both screens, and whether another network (a phone hotspot, say) behaves
the same. Guest and office Wi-Fi often stops devices from seeing each other; that is the network, not the app.

## Known limits
- iOS stops the copy about half a minute after the app leaves the screen, unless music is playing in it. The app says so
  and continues when it is back.
- Shows are copied as they are. Converting to a smaller format to save space is not built.
- Corrections go from the Mac to the phone, not back.
- A phone paired with several Macs talks to one at a time, the most recently used one first.
