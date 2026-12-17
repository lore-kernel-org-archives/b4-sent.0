From: =?utf-8?q?St=C3=A9phane_Grosjean?= <s.grosjean@peak-system.fr>
Subject: [PATCH v12 00/15] can: peak_usb: fixes and input validation
 hardening
Date: Thu, 17 Dec 2026 15:00:46 +0100
Message-Id: <20261217-canfd_check_channel_idx-v12-0-adc1da3ca7b8@peak-system.fr>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/43T207DMAwA0F9BfaYodu488R8ITbk4rAy6qR3Vp
 mn/TjKEVol02qMj59hynFMz0tDR2Dw/nJqBpm7stn0OAB8fmrB2/Tu1XcwHDTJUwJhug+tTXIU
 1hc2qZPT0uerioXUiagcOiHRs8u3dQKk7XOjXt994/PYfFPaFKxnrbtxvh+Ol9gQl76+KWawyQ
 cta5rj3BpMgZl925DbteBz39PWUhqaUmnCO2WUMM5a01xotWm2hivEZhmwZ4xnTIoIO0klrqYq
 JOzGRMZ98JAPJeOermLwTkxlzCj2X3iidWBVTcwyXMZUxsFozgRykrM9MzzB+ozNdHiAIx5NL3
 IVUxcwVy9oyZjImyHgMzBnDVBWzMwzVMmbLzDzl9bFeSCOrGLCrhgA3tjYvbRsdcUNKoCVR52D
 OyRtc+QXJMmuU1ymp/92dz+cfVOcr9NwDAAA=
X-Change-ID: 20261007-canfd_check_channel_idx-a4d7a1a1ee7d
To: Marc Kleine-Budde <mkl@pengutronix.de>, 
 Vincent Mailhol <mailhol@kernel.org>, 
 Wolfgang Grandegger <wg@grandegger.com>, 
 =?utf-8?q?St=C3=A9phane_Grosjean?= <s.grosjean@peak-system.fr>, 
 Dan Carpenter <error27@gmail.com>, Lukas Magel <lukas.magel@posteo.net>
Cc: linux-can@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Tristan Madani <tristmd@gmail.com>, 
 Tristan Madani <tristan@talencesecurity.com>, 
 =?utf-8?q?Stefan_G=C3=BCnther?= <stefangun@pm.me>, 
 Joas Antonio dos Santos <joasantonio108@gmail.com>, stable@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797516061; l=29399;
 i=s.grosjean@peak-system.fr; s=20261020; h=from:subject:message-id;
 bh=IcCAhOWmLDK7otLYSMvBs+h0r1sX9PW7f/FXMa3RYVw=;
 b=RNPTy5u3ZwcJmtWoXrhlDWKMHXZbrFusuHaL4MP/BtAywXOguDosoXaQqIfTe7TNhbtG8HqRY
 JN82J09Hrg8DQj5KK9/CLi+g/iPCwba133x9CmInN+QY5bvMhMObiYQ
X-Developer-Key: i=s.grosjean@peak-system.fr; a=ed25519;
 pk=bP7QV2zvvAKAfConZlUOGKGEcXL64SNUpVUm++Ai+/c=
X-Endpoint-Received: by B4 Relay for s.grosjean@peak-system.fr/20261020 with auth_id=1250
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series contains bug fixes and input validation improvements for
the PEAK-System USB CAN drivers.

Patch 1, by Tristan Madani, fixes a use-after-free of the restart timer
on PCAN-USB disconnect. It was applied together with v9, and Marc asked
to carry it in this series.

Patch 2 fixes CAN error frame generation, where CAN_ERR_CNT overwrote
previously set CAN error flags.

Patch 3 adds bounds checks to the PCAN-USB RX parser, so that
truncated or malformed records are rejected instead of being read
beyond the received data.

Patch 4 replaces the open-coded bitmask operations on the device state
flags with bitops, which makes their updates atomic. Patches 5 and 8
rely on it.

Patch 5 validates the channel numbers received from PCAN-USB FD
devices, rejects records for channels that are not set up, and stops
RX on all channels before they are released, on disconnect as well as
on probe failure.

Patch 6 fixes the RX parsing of self-received RTR frames with SRR set,
which left the RX cursor one byte behind.

Patches 7 and 8 fix related issues found while reviewing the above:
the same channel slot check in the PCAN-USB Pro driver, which applies
alone to stable trees, and the netdevs being registered before their
channels are initialized. Patch 8 also makes the decoders ignore the
records of a channel that is not started.

Patches 9 and 10 add the missing validation of the data received from
PCAN-USB Pro devices: the data length of the CAN frames, and the record
count of the messages, which could make the decoders read past the
received data.

Patch 11 stops dumping stale RX buffer bytes on decode errors, dumps an
undecodable URB only once, and rate limits the decode error messages.

Patches 12 and 13 fix uninitialized data that could be returned to
userspace as the CAN channel ID of the PCAN-USB and of the PCAN-USB
Pro. Patches 14 and 15 stop sending uninitialized stack and heap bytes
to the devices, in the PCAN-USB commands, and in the restart commands
and the TX URBs of all the adapters.

Patches 5, 8 and 11 carry Fixes: tags but no Cc: stable: 5 and 8 rely
on patch 4 and on test_bit_acquire(), and are larger than the stable
rules allow, and 11 doesn't apply without patch 8.

Known issues that predate this series, found while reviewing it, and
left for separate patches:
- peak_usb_ndo_stop() calls close_candev(), which frees the echo skbs,
  before it kills the TX URBs: a TX completion running at the same time
  gets an echo skb that is being freed, passes it to netif_rx() and
  frees it again (use-after-free and double free, reproduced with KASAN
  by closing an interface while it sends, on the series base as on this
  version). The TX URBs still in flight when the interface is closed
  are never freed either (seen with kmemleak);
- the restart URBs are not anchored, so their completion may run after
  ndo_stop();
- the endpoint types are not checked at probe, and the PCAN-USB FD data
  endpoints are used as given in the firmware info;
- pcan_usb_wait_rsp() checks neither the length nor the function of the
  PCAN-USB command responses;
- on unbind, the bus off and stop commands don't reach the device, as
  the USB core disables the endpoints before calling disconnect().

An LLM-based coding assistant was used for most patches of this series:
to analyse the review reports and the driver code, to draft parts of the
fixes and of the commit messages, and to review the patches before
posting. I reviewed, built and tested all the changes on the hardware
and take full responsibility for them. Up to v8, this was recorded with
Assisted-by: tags, which this version drops after commit 1e035297ffda
("docs: remove Assisted-by references").

---
Changes in v12:
- Patch 5: don't log "failed resubmitting read bulk urb" when the RX
  completion handler fails to resubmit its URB with -EPERM: the URB is
  then being poisoned by peak_usb_stop_rx() or killed by
  peak_usb_ndo_stop() on purpose. This already happened on close
  before this series.
  Found by Sashiko AI review on v11:
  https://lore.kernel.org/r/sashiko-outbox-270975@kernel.org
  The issues that predate this series reported on the same patch are
  fixed by patches 7 and 8:
  https://lore.kernel.org/r/179748354374.3144.10339155198450567333@kernel.org
- Patch 7: commit message only: say what a backport of this patch alone
  leaves open: without patch 5, clearing the slot doesn't wait for a
  decoder that has already read it, which matters only with a host
  controller that gives back URBs from a task, like vhci_hcd (USB/IP).
  Found by Sashiko AI review on v11:
  https://lore.kernel.org/r/179748354507.3144.3195060162573549284@kernel.org
- Patch 8: no change for the two issues reported on v11:
  https://lore.kernel.org/r/sashiko-outbox-270978@kernel.org
  https://lore.kernel.org/r/179748354634.3144.15482603569876903137@kernel.org
  the records received by the RX URBs of a channel being opened were
  already dropped during dev_start(), and are now also dropped during
  dev_set_bus(dev, 1), which is the price of never decoding the records
  of a channel whose open fails; submitting the RX URBs only once the
  bus is on would close both windows but reorders peak_usb_start(), so
  it is left for a separate linux-can-next patch. synchronize_net() in
  ndo_stop() is kept unconditional: closing is a slow path.
- Patch 10: add Cc: stable, as for patch 9, which fixes the same
  PCAN-USB Pro decoder; it applies alone on the base.
- Patch 11: commit message only: the dump and the messages each call
  net_ratelimit(), which is a single limiter, so "rate limited
  separately" was inaccurate.
- Patch 12: no change: the PCAN-USB command helpers returning 0 once
  the device is disconnected predates this series, and making the
  ethtool EEPROM operations return -ENODEV then is left for a separate
  linux-can-next patch:
  https://lore.kernel.org/r/sashiko-outbox-270981@kernel.org
  The same issue reported for the PCAN-USB Pro is fixed by patch 13:
  https://lore.kernel.org/r/179748354760.3144.406026677583472250@kernel.org
- Patch 15: also allocate the TX URB buffers with kzalloc(): every TX
  URB sends its whole buffer (512 bytes for the PCAN-USB FD family),
  of which dev_encode_msg() only writes the message. New subject, was
  "can: peak_usb: don't send uninitialized heap bytes in restart
  commands". Found by a review of the series with an LLM assistant
  before posting.
- Other patches: no change.
- Tested with the whole series built against v7.0, on two benches: a
  PCAN-USB X6 (three modules), a PCAN-USB Pro FD, a PCAN-USB FD and a
  PCAN-USB, with a PCAN-PCIe FD or a PCAN-USB Pro as sender: each device
  unbound and rebound 20 times with its channels up under traffic,
  frames received by each channel 0 while its sibling channel 1 is
  opened and closed 30 times, first opens under traffic, CAN and CAN FD
  data on all channels and module removal with the interfaces up. No
  BUG/WARN. With a test-only 2 ms delay before the RX URB resubmission,
  closing every FD channel 30 times under traffic logged "failed
  resubmitting read bulk urb: -1" 1040 and 359 times (one count per
  bench) with the series base, 1068 and 360 times with v11, and never
  with v12. Messages logged on unbind (-ENOENT resubmit errors, as the
  USB core disables the endpoints before calling disconnect(), and
  fragmented records from a Pro FD after its rebind) show up with the
  series base as well, so they are left for separate patches.
  The tests above were run before the TX buffers of patch 15 were
  allocated with kzalloc(). The final series was then run again on the
  bench without the X6: channel 1 opened and closed 30 times under
  traffic, CAN and CAN FD frames of every length sent by the PCAN-USB
  FD, the Pro FD and the Pro, 180 frames sent by the PCAN-USB, and
  module removal: no frame lost or corrupted, no BUG/WARN.
  The final series was also run on a v7.4-rc5 debug kernel (KASAN,
  lockdep, UBSAN, DEBUG_OBJECTS, kmemleak): unbind/rebind, sibling
  open/close and the -EPERM test with the series base and with v12,
  first opens, CAN and CAN FD data and module removal with v12, without
  any report. Closing a channel while it sends hits, with the series
  base as with v12, the first of the known issues listed above.
- Link to v11: https://lore.kernel.org/r/20261215-canfd_check_channel_idx-v11-0-f90986b7ff65@peak-system.fr

Changes in v11:
- Patch 8: set PCAN_USB_STATE_STARTED only at the end of a successful
  peak_usb_start(), after the bus on and the CAN_STATE_ERROR_ACTIVE
  store. It was set before dev_set_bus(dev, 1) and left set when that
  failed, and ndo_stop() never runs for a netdev whose open failed: the
  decoders then still handled the records of that closed channel, and a
  bus-off record could re-arm restart_work after close_candev(). The
  records received between bus on and the end of peak_usb_start() are
  now dropped, like the ones received before the open.
  Found by Sashiko AI review on v10 (patches 4 and 8):
  https://lore.kernel.org/r/179713761617.3133.10991727130789855106@kernel.org
  https://lore.kernel.org/r/179713761896.3133.14123232738441270694@kernel.org
- Patch 8: reword the comment of the dev_err() of
  pcan_usb_get_can_channel_id(), and say in the commit message that the
  command helpers still log with netdev_err() during probe, which is
  left for a separate linux-can-next patch (Low issue of the same
  report).
- Patch 7: commit message only: the window it closes exists in every
  kernel since d8a199355f8f, not only between patches 7 and 8 of this
  series, so add Cc: stable. The patch applies alone on the base.
  Found by Sashiko AI review on v10:
  https://lore.kernel.org/r/179713761751.3133.331873182762176585@kernel.org
- Patch 4: no change: the issue reported on it is fixed in patch 8,
  which is the one that relies on the bit being clear for every closed
  channel (the open-coded version had the same gap).
- Other patches: no change.
- Tested with the whole series built against v7.0, on a PCAN-USB X6
  (three modules), a PCAN-USB FD and a PCAN-USB Pro FD, with a
  PCAN-PCIe FD as sender: a test-only hook failed the open of every
  channel 1 with -EIO right after a successful bus on, its channel 0
  being up. With v10, each closed channel 1 still received the 1000
  frames sent on the bus and its CAN state went to ERROR-ACTIVE; with
  v11 it received none and stayed STOPPED, then reopened normally. Also
  frames received by each channel 0 while its sibling channel 1 is
  opened and closed 30 times (120 closes: 3 frames lost with v10, 7
  with v11), 150 first opens of a device under traffic, CAN and CAN FD
  data on all channels and module removal with the interfaces up. No
  BUG/WARN.
- Link to v10: https://lore.kernel.org/r/20261211-canfd_check_channel_idx-v10-0-dae38e6429e4@peak-system.fr

Changes in v10:
- Rebase on linux-can-next-for-7.5-20261210. Marc took the v9 patches
  out of the linux-can-next pull request until the issues found by
  Sashiko are fixed, and asked for this v10:
  https://lore.kernel.org/r/20261207-innocent-tuatara-of-fury-873439-mkl@pengutronix.de
  https://lore.kernel.org/r/20261207-curious-laughing-grasshopper-9834ab-mkl@pengutronix.de
- New patch 1: Tristan Madani's "can: peak_usb: fix use-after-free on
  PCAN-USB disconnect" (v3), applied together with v9, unchanged, with
  my Reviewed-by given on the list:
  https://lore.kernel.org/r/20261030112039.422849-1-tristmd@gmail.com
  The v9 patches are renumbered: v9 patches 1 to 14 are now 2 to 15.
- Patch 7 (was 6): commit message only: add Marc's paragraphs on the
  window between this patch and patch 8, written from my answer to the
  Sashiko review of the pull request.
- Patch 8 (was 7): squash "can: peak_usb: ignore the records of a
  channel that is not started", as Marc asked, instead of a separate
  fix on top of the pull request:
  https://lore.kernel.org/r/20261207-peak_usb_not_started-v1-1-ba95ea384ee9@peak-system.fr
  Changes since that v1, after its Sashiko review:
  https://lore.kernel.org/r/sashiko-outbox-254537@kernel.org
  - drop the bypass that let the RX callback decode the URBs of a
    channel that is not started when its siblings were open: it let a
    timestamp record be decoded before or during the time reference
    initialization of the channel being opened (High and first Medium
    issues);
  - wait for the readers with synchronize_net() instead of
    synchronize_rcu(), since ndo_stop() runs under RTNL (Medium);
  - set the STARTED bit after smp_mb__before_atomic() and read it with
    test_bit_acquire(), so that a decoder that sees the channel started
    also sees what dev_start() did (Medium);
  - kill the RX URBs of the channel right after clearing the bit, so
    that the records of its siblings carried by these URBs are not
    lost for a whole grace period (v1 lost about 3 frames of a sibling
    per close; now at the level of the code without the fix).
  The cover letter of that v1 also corrected my reply to the Sashiko
  review of 17/24: the records for a channel that is not started were
  not seen on hardware, the race was found by review only.
- Not changed: the netdev_err() calls of the command helpers before
  register_candev(), reported by Sashiko on v9 07/14 and answered on
  2026-11-26: cosmetic, for a separate linux-can-next patch.
- Patches 2 to 6 and 9 to 15: no change, apart from the rebase.
- Tested with the whole series built against v7.0 (same peak_usb code
  as v9 plus the squashed fix), on a PCAN-USB X6 (three modules), a
  PCAN-USB FD and a PCAN-USB Pro FD, with a PCAN-USB Pro as sender:
  frames received by each channel 0 while its sibling channel 1 is
  opened and closed 30 times (4 runs, 480 closes: 27 frames lost, 18
  without the fix); 150 first opens of a device under traffic; CAN and
  CAN FD data on all channels; module removal with the interfaces up.
  No BUG/WARN. The races fixed in patch 8 were not reproduced.
- Link to v9: https://lore.kernel.org/r/20261126-canfd_check_channel_idx-v9-0-abe0099b4585@peak-system.fr

Changes in v9:
- Rebase on linux-can/main (aa40afa831eb), which now contains
  "can: peak_usb: pcan_usb_fd_decode_buf(): accept short uCAN
  end-of-list records". No conflict and no code change: v8 received no
  review.
- Patch 4: change the Fixes: tag to 0a25e1f4f185, which introduced the
  unchecked usb_if->dev[] indexing; a6921dd524fe only added the range
  check. Patch 4 covers the NULL pointer dereference fixed by Joas
  Antonio dos Santos' patch, which uses the same Fixes: tag:
  https://lore.kernel.org/r/20261110-pcan-usb-fd-nodev-v1-1-fc11effbfafa@gmail.com
- Drop the Assisted-by: LLM tags, after commit 1e035297ffda ("docs:
  remove Assisted-by references"), and describe the tool use in the
  cover letter instead.
- Tested again on the new base, with PCAN-USB Pro FD, PCAN-USB FD,
  PCAN-USB Pro and PCAN-USB on the same bus, the driver built against
  v7.0 and checked with usbmon: probe; CAN channel ID read and write on
  both PCAN-USB Pro channels; about 300 bus-off/auto-restart cycles on
  five channels, then 85 on all six; hot unplug and re-plug of each
  adapter during traffic; module removal with all the interfaces up
  while bus-offs were occurring. An auto-restart that fired while the
  last interface was being unbound failed with -ENOENT and was logged:
  this is pre-existing and part of the restart issues left for a
  separate series. In a second setup, a PCAN-USB X6 (three modules, six
  channels) was tested with the same driver: probe; about 300
  bus-off/auto-restart cycles on each of its channels; hot unplug and
  re-plug during traffic; module removal with all the interfaces up.
  CAN FD data was also checked at 500 kbit/s and 2 Mbit/s with bitrate
  switch between the six X6 channels and those of a PCAN-USB FD and a
  PCAN-USB Pro FD, each channel sending in turn, then all of them at
  once: about 486000 received frames, none lost or corrupted.
- Link to v8: https://lore.kernel.org/r/20261103-canfd_check_channel_idx-v8-0-4e8b2c0a8806@peak-system.fr

Changes in v8:
- Drop v7 patches 2 ("can: peak_usb: add missing includes", by Marc)
  and 3 ("can: peak_usb: sort ctrlmode_supported flags"), which are
  cleanups, so that this series only carries fixes. None of the fixes
  depends on them. I'll send them to linux-can-next once net-next
  reopens, unless Marc prefers to apply his patch directly. The
  remaining patches are renumbered: v7 patches 4 to 13 are now 2 to 11.
- Patch 3 (was 5): kept in this series, since patches 4 and 7 rely on
  the atomic state flag updates.
- Patch 7 (was 9): commit message only: name the multi-channel
  adapters that share the interface resources (PCAN-USB Pro FD and
  PCAN-USB X6) instead of the single-channel PCAN-USB FD, and say that
  the command buffer released on failure belongs to all the CAN FD
  adapters.
- Patch 10 (was 12): drop the trailing colon of the PCAN-USB Pro "got
  unsupported rec in usb msg" message, since this message and the dump
  of the URB are rate limited separately, and say so in the commit
  message.
  Found by Sashiko AI review on v7:
  https://lore.kernel.org/r/179349933002.3127.4498885660427450789@kernel.org
- New patch 12: pass the dev_num argument of the PCAN-USB Pro GETDEVID
  record, which pcan_msg_add_rec() read with va_arg() without the
  caller passing it, and which could be returned as the CAN channel ID.
  Found by Sashiko AI review on v7:
  https://lore.kernel.org/r/179349933109.3127.16204326690893554658@kernel.org
- New patch 13: don't send uninitialized stack bytes to PCAN-USB
  devices when setting the bitrate or the CAN channel ID. Pre-existing
  issue found by Sashiko AI review on v7, same report as above.
- New patch 14: allocate the buffer of the asynchronous restart
  commands with kzalloc(), since none of the adapters fills the whole
  part of it that is sent to the device. Pre-existing issue, found
  while checking the other adapters for the issue fixed by patch 13.
- Not changed, after review of v7:
  - patch 4 (was 6): on probe failure, peak_usb_stop_rx() clears
    CONNECTED before the failing channel is unregistered, so that its
    ndo_stop() neither sends bus off nor turns off the calibration
    messages. This path is only reached when sending bus off to this
    channel has just failed, so these commands would most likely fail
    as well, and patch 7 removes this call;
  - asynchronous restart URBs not killed before free_candev():
    pre-existing, left for the separate series announced in v6;
  - pcan_usb_wait_rsp() checks neither the length nor the function of
    the response: pre-existing, left for a later hardening series.
- Tested on PCAN-USB Pro, PCAN-USB Pro FD, PCAN-USB FD and PCAN-USB on
  the same bus, with the driver of this series built against v7.0,
  checked with usbmon: probe; bitrate changes (250k/500k) and CAN
  channel ID writes on PCAN-USB, which also re-enumerates the device;
  CAN channel ID read and write with ethtool -e/-E on both PCAN-USB Pro
  channels; about 40 bus-off/auto-restart cycles on all six channels;
  hot unplug and re-plug of each adapter during TX/RX traffic with its
  interfaces up; module removal with all the interfaces up. The new
  error paths of the decoders were not exercised.
- Link to v7: https://lore.kernel.org/r/20261030-canfd_check_channel_idx-v7-0-fc4a3faf3acf@peak-system.fr

Changes in v7:
- Patch 3: also sort the flags added to ctrlmode_supported at runtime
  in pcan_usb_init().
  Found by Sashiko AI review on v6:
  https://lore.kernel.org/r/179281433115.3130.15136732593858786026@kernel.org
- Patch 6: on probe failure, also stop RX on the channel being probed,
  which may already be open at this point of the series, and not only on
  its previous siblings, as the comment of peak_usb_stop_rx() says. The
  remaining use-after-free on this path is pre-existing and fixed by
  patch 9.
  Found by Sashiko AI review on v6:
  https://lore.kernel.org/r/179281433224.3130.6010222623227756144@kernel.org
- Patch 9: don't log "can%d removed" for channels that were created but
  never registered, when probing fails. Commit message: the RX of the
  channels already registered is still stopped if registering a later
  one fails.
  Found by Sashiko AI review on v6:
  https://lore.kernel.org/r/179281433446.3130.6290059781976829176@kernel.org
- Patch 11: commit message only: describe what the old
  pcan_usb_pro_wait_rsp() code could actually do (accept a truncated
  response and return stale request bytes as the channel id), instead of
  walking past the command buffer, which the current callers prevent.
  Found by Sashiko AI review on v6:
  https://lore.kernel.org/r/179281433565.3130.14307625292135673040@kernel.org
- Patch 3: add the Assisted-by: tag.
- Not changed, after review of v6:
  - PCAN-USB restart timer not stopped before free_candev() (reported
    on patch 9): this is fixed by Tristan Madani's patch, which is
    independent of this series and applies on top of it:
    https://lore.kernel.org/r/20261025210256.629830-1-tristan@talencesecurity.com
  - patch 8: the pre-existing NULL usb_if dereference and use-after-free
    on the probe error path are fixed by patch 9; a record for an unset
    channel still stops the decoding of the URB, and can no longer
    happen once patch 9 is applied, while patch 12 rate limits the dump;
  - patches 6 and 9: bus-off not sent to a still attached device when
    CONNECTED is cleared before unregister_candev() (probe failure with
    an opened channel, unbind): pre-existing, left for the separate
    series announced in v6, together with the netdev_err() messages of
    the command helpers during probe.
- Tested on PCAN-USB Pro FD, PCAN-USB Pro and PCAN-USB plugged on the
  same hub, with the driver of this series built against v7.0: probe,
  hot unplug and re-plug of the PCAN-USB Pro FD and of the PCAN-USB
  with their interfaces up (one "removed" message per registered
  channel), module removal with all the interfaces up. The probe error
  path that skips the message for unregistered netdevs was not
  exercised.
- Link to v6: https://lore.kernel.org/r/20261022-canfd_check_channel_idx-v6-0-197704231551@peak-system.fr

Changes in v6:
- Patch 6: clear CONNECTED under RTNL in peak_usb_stop_rx(), so that it
  is serialized with peak_usb_ndo_open(): no RX URB can be anchored but
  not yet submitted when the RX anchors are poisoned, which made
  usb_poison_anchored_urbs() busy-wait.
  Found by Sashiko AI review on v5:
  https://sashiko.dev/#/patchset/20261020-canfd_check_channel_idx-v5-0-a62b35b867f0@peak-system.fr?part=6
- Patch 7: update rx_bytes together with rx_packets, once the SRR byte
  has been checked, so that a frame dropped because this byte is
  missing is not counted.
  Found by Sashiko AI review on v5:
  https://sashiko.dev/#/patchset/20261020-canfd_check_channel_idx-v5-0-a62b35b867f0@peak-system.fr?part=7
- Patch 4: add Cc: stable, since patch 7, which is tagged for stable,
  relies on the bounds check it adds.
  Found by Sashiko AI review on v3:
  https://lore.kernel.org/r/179262353124.3131.13235647451945152794@kernel.org
- New patches 10 and 11: validate the data length of PCAN-USB Pro CAN
  records, and don't read past the received message in the PCAN-USB Pro
  decoders. Pre-existing issues found by Sashiko AI review on v3 to v5:
  https://lore.kernel.org/r/179264019905.3131.17443314322038603114@kernel.org
- Patch 12 (was 10): also remove the dumps done by the PCAN-USB Pro and
  FD decoders, which dumped the same URB a second time without any rate
  limit, and rate limit the decode error messages. New subject.
  Found by Sashiko AI review on v3 to v5:
  https://lore.kernel.org/r/179264020123.3131.12155600294986434879@kernel.org
- New patch 13: don't return an uninitialized PCAN-USB CAN channel ID.
  Pre-existing issue found by Sashiko AI review on v5:
  https://lore.kernel.org/r/179264020017.3131.2617691177294766125@kernel.org
- Patches 6 to 13: add the Assisted-by: tag, as required by
  Documentation/process/coding-assistants.rst.
- Not changed, after review:
  - patch 8: a record for an unset channel still stops the decoding of
    the URB, as the other malformed records do, and as in patch 6. This
    can no longer happen once patch 9 is applied;
  - PCAN-USB with CC_LEN8_DLC (reported on v3): checked on hardware
    (firmware 8.6.1), the device puts DLC data bytes in the records with
    a DLC of 9 to 15, so advancing the RX cursor by the DLC is correct;
  - the other pre-existing issues reported on v5 (asynchronous restart
    URBs and PCAN-USB restart timer not drained on disconnect, bus-off
    not sent on unbind, driver-loaded state not cleared on probe
    failure) will be addressed in a separate series;
  - patch 9: the "can%d removed" message logged on probe failure, and
    the netdev_err() messages of the command helpers during probe, are
    left as they are: they are cosmetic, and will be dealt with in that
    separate series.
- Tested on PCAN-USB, PCAN-USB Pro and PCAN-USB Pro FD on the same bus:
  probe, ethtool -e, reception of Classical CAN data and RTR frames of
  all lengths, of len8_dlc frames, and of back-to-back bursts, module
  removal with all the interfaces up, hot unplug of the PCAN-USB Pro and
  of the PCAN-USB Pro FD during RX and TX traffic. The new error paths
  of patches 10 to 13 were not exercised, since they need a malformed
  device.
- Link to v5: https://lore.kernel.org/r/20261020-canfd_check_channel_idx-v5-0-a62b35b867f0@peak-system.fr

Changes in v5:
- Register the netdevs only once all the channels of the interface are
  initialized, since they share resources during the init of a sibling
  (patch 9).
- Link to v4: https://lore.kernel.org/r/20261020-canfd_check_channel_idx-v4-0-bfbde81f8bab@peak-system.fr

Changes in v4:
- Register the netdev only once the channel is initialized, instead of
  only reordering unregister_candev() and dev_free() on probe failure
  (patch 9).
- Link to v3: https://lore.kernel.org/r/20261020-canfd_check_channel_idx-v3-0-74d17c5a599e@peak-system.fr

Changes in v3:
- Fix out-of-bounds read of the error counters in PCAN-USB bus events.
- Harden channel handling in PCAN-USB FD: publish/read channel slots
  with smp_store_release()/READ_ONCE(), clear them on teardown, stop RX
  on all channels on disconnect and on the siblings on probe failure,
  and reject ndo_open() once disconnected.
- Fix RX cursor desync for self-received RTR frames with SRR.
- Replace open-coded bitmask operations with bitops.
- Add channel slot checks to PCAN-USB Pro.
- Unregister the netdev before dev_free() on probe failure.
- Only dump received bytes, rate limited, on decode error.
- Link to v2: https://patch.msgid.link/20261009-canfd_check_channel_idx-v2-0-f7b772929791@peak-system.fr

Changes in v2:
- Kill all pending RX URBs before unregistering sibling netdevs.
- Reject records targeting unavailable channels during device
  initialization in rare corner cases involving malformed device
  input.
- Link to v1: https://patch.msgid.link/20261008-canfd_check_channel_idx-v1-0-0a3bb82f4e09@peak-system.fr

---
Stefan Günther (1):
      can: peak_usb: fix missing CAN_ERR_FLAG when reporting error counters

Stéphane Grosjean (13):
      can: peak_usb: harden PCAN-USB message validation
      can: peak_usb: replace open-coded bitmask operations with bitops
      can: peak_usb: harden channel handling in PCAN-USB FD
      can: peak_usb: fix RX cursor desync for self-received RTR frames with SRR
      can: peak_usb: reject records for unset channels in PCAN-USB Pro
      can: peak_usb: register the netdevs only once all channels are set up
      can: peak_usb: validate the data length of PCAN-USB Pro CAN records
      can: peak_usb: don't read past the message in PCAN-USB Pro decoders
      can: peak_usb: dump undecodable URBs once and rate limit decode errors
      can: peak_usb: don't return an uninitialized PCAN-USB CAN channel ID
      can: peak_usb: pass the dev_num argument of PCAN-USB Pro GETDEVID
      can: peak_usb: don't send uninitialized stack bytes to PCAN-USB devices
      can: peak_usb: don't send uninitialized heap bytes to the device

Tristan Madani (1):
      can: peak_usb: fix use-after-free on PCAN-USB disconnect

 drivers/net/can/usb/peak_usb/pcan_usb.c      |  76 +++++++++-----
 drivers/net/can/usb/peak_usb/pcan_usb_core.c | 146 +++++++++++++++++++++------
 drivers/net/can/usb/peak_usb/pcan_usb_core.h |  10 +-
 drivers/net/can/usb/peak_usb/pcan_usb_fd.c   | 115 +++++++++++++++------
 drivers/net/can/usb/peak_usb/pcan_usb_pro.c  |  97 +++++++++++++-----
 5 files changed, 328 insertions(+), 116 deletions(-)
---
base-commit: 06462e38bdea32192e8d1404421b5db1e62ef07a
change-id: 20261007-canfd_check_channel_idx-a4d7a1a1ee7d

Best regards,
-- 
Stéphane Grosjean <s.grosjean@peak-system.fr>

