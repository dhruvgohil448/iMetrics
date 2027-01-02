# Physical iPhone accessory checks

Use a consenting owner’s test iPhone and the Debug build. Standard Debug supports QA-13 and QA-15. For QA-14 use [managed Debug](../../README.md#debug-signing-on-another-mac) with NFC Tag Reading and Sign in with Apple. Leave QA-14 pending on a Personal Team. Run the charging tests over a wireless Xcode connection so the USB cable cannot supply power.

In the Test navigator, run ChargingObservationTests. Check that both tests beginning with testPhysical ran. The cancellation test skips if the initial power state is unavailable or the phone is already powered. Repeat unplugged if it skips. These tests cover monitoring cleanup only.

Start **Full inspection → Device & purchase details**. Select only accessories on hand. Complete consent and safety preflight, then open **All checks**. Stop immediately for any safety concern.

| Record | Steps | Expected evidence |
|---|---|---|
| QA-13 | Open **Connectivity → Accessories**. Choose a uniquely named, already connected BLE accessory with a readable Battery Service. Repeat with Bluetooth disabled and with the accessory disconnected. | Only a valid battery byte permits saving. The report contains no accessory name or battery value. A disconnect or denial cannot produce a new reading. |
| QA-14 | Choose **Read NFC test tag**. Present one known NDEF test tag. Repeat with cancellation and timeout. Use no payment or identity cards. | Only a nonempty NDEF record allows review. The report contains no tag ID or contents. Cancellation clears the pending reading. |
| QA-15 | Open **Battery & device**. Start unplugged and off the pad. Begin wired monitoring, then connect a known-good cable. Disconnect it. Start wireless monitoring separately and place the phone on the powered pad without a cable. Repeat already powered and with no power applied for 30 seconds. | An unplugged-to-charging or full transition opens buyer review. An unknown state, timeout or already powered start cannot produce a new observation. Confirm wired and wireless answers stay separate after relaunch. |

Repeat each scenario three times. Record the model, OS, build, actual observations and redacted evidence in [DeviceQA.csv](DeviceQA.csv). Record blocked or skipped trials explicitly. A successful interaction does not establish hardware health, power source, charging standard or wattage.
