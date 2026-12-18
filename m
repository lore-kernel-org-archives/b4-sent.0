From: Bryam Vargas <hexlabsecurity@proton.me>
Subject: [PATCH mt76 v2 0/3] wifi: mt76: mt792x: limit USB resets, reset on
 -EPROTO
Date: Fri, 18 Dec 2026 16:05:10 -0500
Message-Id: <20261218-b4-disp-a80ea67b-v2-0-1153167fdeba@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/2WNywrCMBREf6XctVeamEctIv6HdJGkV43Qh0kUo
 fTfTX2sXM4wc84EkYKnCHUxQaCHj37oc+CrAtzF9GdC3+YMvOSKcVahFdj6OKKpSjJKW+RCGyY
 q0W65hnwbA5388408Qpe0gubTxru9kksL7bsLdLtnY/qNKUbzNtbF7k+44Va77MIHQ4bcSamkE
 i3p8jCGIQ39uqP9ArYmErqh63yqC2lL6RyTlp0ENPP8AjAZ5k7xAAAA
X-Change-ID: 20261218-b4-disp-a80ea67b-247a1484d927
To: Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>, Felix Fietkau <nbd@nbd.name>
Cc: linux-usb@vger.kernel.org, WangYuli <wangyuli@uniontech.com>, 
 Rong Yan <rong.yan@mediatek.com>, Sean Wang <sean.wang@mediatek.com>, 
 Shayne Chen <shayne.chen@mediatek.com>, Deren Wu <deren.wu@mediatek.com>, 
 linux-wireless@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Xu Rao <raoxu@uniontech.com>, Hao Zhang <hao.zhang@mediatek.com>, 
 Nelson Yu <nelson.yu@mediatek.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797627910; l=7177;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=12fUjQGEm5rYGDgikW6Ee574qwNggOqKtDVdvHcfUhc=;
 b=ikq81KDJo9PNEjHbYxWekuij+NhVcd+zJwaehp2It0FZqo9mrVIq1j7K1L2kuUEBNqYrSP6Z8
 aUbNQri5AwXARiNw9iUV5VgQNpAYYQ4fZpqmnie8TJId9JkfISPoZuo
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In mt792x-usb, a control request that times out marks the bus hung and
queues a USB reset of the device. Nothing limits these resets. A device
that fails again after every probe is reset every time: 58 resets in
240 s on the MT7921U software model below, and they keep coming. Each
reset also resets the Bluetooth function of a combo device.

A transfer that fails with -EPROTO on a device that stays attached
gets no reset. A vendor request that fails this way marks the device
removed: no register access after that, and nothing resets it. An MCU
command that fails this way returns the error at once, and so does
every command after it while the endpoint keeps failing.

  1/3  limits the resets to three, each at least 1 s after its error
       and not before the device has been bound for 10 s (60 s before
       the third). At the next error it gives up, with no more resets:
       1 s later it prints one line and closes the interfaces, unless
       the device is gone or unbound by then. The count starts from
       zero at an error 10 minutes or more after the last reset
       request, and when mt792x-usb is unloaded. It also starts from
       zero when the USB core removes the device, unless a reset that
       the driver asked for is still to be counted, as after a failed
       reset.
  2/3  -EPROTO on a vendor request marks the bus hung and queues the
       reset.
  3/3  -EPROTO on an MCU command does the same.

The limit comes first: with 2/3 and 3/3 and no limit, a device whose
error comes back after every probe would be reset every time.

Outside a test, I have not seen -EPROTO on an mt792x device that stays
attached. In every run here the error is injected. On real adapters,
-EPROTO on the command endpoint showed up twice, each time after a
test changed the state of the endpoint from the host side (3/3's
notes). The case for 2/3 and 3/3 is what the driver does when the
error does happen: no register access, or no command that works, and
nothing in the driver recovers from it. Today the log has one line,
or none.

The series needs three fixes that are posted on their own, because it
makes the faults they fix easier to reach. 1/3 applies on top of the
first one:

  https://lore.kernel.org/all/20261218-b4-disp-32b7c47a-v1-1-2c556564de70@proton.me/
    wifi: mt76: mt792x: queue at most one USB reset per binding
    (2/3 and 3/3 add more ways to ask for a USB reset)
  https://lore.kernel.org/all/20261217-b4-disp-38642e5c-v1-1-b15c52eff956@proton.me/
    wifi: mt76: mt7925: fail the hardware init when it stops on a
    hung bus (2/3 and 3/3 give mt7925u two more ways to mark the bus
    hung during the init)
  https://lore.kernel.org/all/20261218-b4-disp-2d130fbf-v2-1-a7e077da80eb@proton.me/
    wifi: mt76: mt7921, mt7925: do not fail a scheduled scan stop
    (1/3 closes the interfaces when it gives up, on a hung bus)

Tested with software models of the MT7921U and the MT7925U (raw_gadget
on dummy_hcd), under KASAN and lockdep. The mt76 directory of the mt76
tree (github.com/nbd168/wireless, branch mt76) at 5b05cc15b1f4 is
built as modules for a 7.4-rc5 kernel from wireless-next at
cf8d283d5db6. A modified dummy_hcd fails chosen transfers with -EPROTO
while the model stays attached. W=1 and sparse print no compiler or
sparse warning for the mt76 directory, with or without the patches and
the three fixes. The "after" runs have the series and the three fixes,
the scheduled-scan fix in its v2:
  https://lore.kernel.org/all/20261218-b4-disp-2d130fbf-v2-0-a7e077da80eb@proton.me/
The 58 resets, and the "before" results marked (v1) in the notes, are
from v1's runs; some of those had no lockdep. Some runs add lab
delays, the same in the trees they compare, to make a narrow window
wide. An earlier version of 2/3 was also run on one MT7921AU through
QEMU USB passthrough, on the mt76 tree at b46b0a6506b6, without
lockdep (2/3's notes).

Not tested: the series on a real adapter. A 32-bit kernel. WoWLAN.
btusb on a second interface of the device: a lab delay stands for its
disconnect.

mt76x0u, mt76x2u and mt7663u keep their handling of -EPROTO, and an RX
URB that completes with -EPROTO is still dropped. Since 15ef41b57982,
mt76x0u and mt76x2u also queue a USB reset at a control timeout, with
no limit, but only once their probe has loaded the firmware and
registered the device: a timeout in the probe queues none. mt7921u
and mt7925u load the firmware from the init work after the probe, and
a timeout there queues one. A fault that comes back after the probe
of an mt76x0u or mt76x2u device would still get a reset each time
(by reading). This series does not change those drivers: it was run
only on mt792x devices.

Changes in v2:
 - New fix above: the reset work no longer clears usb_reset_pending [3]
 - 1/3: both drivers' disconnects disable the reset work first [1]
 - 1/3: the give-up runs from the work 1 s after the error, and prints
   its line only for an attached device [1]
 - 1/3: every reset waits at least 1 s after its error; the "queueing
   device reset" line is printed when the reset is asked for
 - 1/3: no reset is asked for an unbinding interface or a gone device
 - 1/3: a reset that ends in a new enumeration is counted (v1's notes);
   an unplug before the reset unbinds the driver is not
 - 1/3: the probe error paths disable the reset work before they free
   the queues
 - 1/3: mt792xu_queue_usb_reset() calls might_sleep()
 - 2/3: code unchanged; notes say why the probe does not fail [2]
 - 3/3: mt792xu_reset_on_bus_error() calls mt792xu_bus_error() [3];
   comment on the bus_hung check reworded [3]; Fixes tags added
 - All: subjects shortened; 1/3's commit message rewritten and 3/3's
   extended; notes rewritten for the v2 behaviour
v1: https://lore.kernel.org/all/20261218-b4-disp-1d164c1d-v1-0-3e4a4e9c9e3a@proton.me/

[1] https://sashiko.dev/#/patchset/20261218-b4-disp-1d164c1d-v1-0-3e4a4e9c9e3a@proton.me?part=1
[2] https://sashiko.dev/#/patchset/20261218-b4-disp-1d164c1d-v1-0-3e4a4e9c9e3a@proton.me?part=2
[3] https://sashiko.dev/#/patchset/20261218-b4-disp-1d164c1d-v1-0-3e4a4e9c9e3a@proton.me?part=3

---
Bryam Vargas (3):
      wifi: mt76: mt792x: limit the USB device resets
      wifi: mt76: mt792x: reset on vendor request -EPROTO
      wifi: mt76: mt792x: reset on MCU command -EPROTO

 drivers/net/wireless/mediatek/mt76/mt76.h       |   1 +
 drivers/net/wireless/mediatek/mt76/mt7921/usb.c |  17 +-
 drivers/net/wireless/mediatek/mt76/mt7925/usb.c |  16 +-
 drivers/net/wireless/mediatek/mt76/mt792x.h     |   7 +-
 drivers/net/wireless/mediatek/mt76/mt792x_usb.c | 288 ++++++++++++++++++++++--
 drivers/net/wireless/mediatek/mt76/usb.c        |  13 ++
 6 files changed, 319 insertions(+), 23 deletions(-)
---
base-commit: 5b05cc15b1f4ca4dd7f0da47e94cc44f897455a5
change-id: 20261218-b4-disp-a80ea67b-247a1484d927
prerequisite-message-id: <20261218-b4-disp-32b7c47a-v1-1-2c556564de70@proton.me>
prerequisite-patch-id: 7c9a1c7e6697b1515aa00ce6c7ac97ed5d0ef633

Best regards,
--  
Bryam Vargas <hexlabsecurity@proton.me>

