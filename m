From: Bryam Vargas <hexlabsecurity@proton.me>
Subject: [PATCH mt76 0/3] wifi: mt76: mt792x: limit the USB resets, recover
 from -EPROTO
Date: Fri, 18 Dec 2026 04:37:12 -0500
Message-Id: <20261218-b4-disp-1d164c1d-v1-0-3e4a4e9c9e3a@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWM0QqDMAwAf0XyvIDpStX9ytiDbaJmMCeNGwPx3
 9fNxzu428Akqxhcqg2yvNX0ORegUwVp6udRULkwuNoFctRi9MhqCxJT8IkYQ9c3tecuxnMLJVu
 yDPr5L6/wWJsAt8PaK94lrb8b7PsXQSdbLnoAAAA=
X-Change-ID: 20261218-b4-disp-1d164c1d-69a704d9bb38
To: Ryder Lee <ryder.lee@mediatek.com>, Felix Fietkau <nbd@nbd.name>, 
 Lorenzo Bianconi <lorenzo@kernel.org>
Cc: linux-kernel@vger.kernel.org, Sean Wang <sean.wang@mediatek.com>, 
 WangYuli <wangyuli@uniontech.com>, linux-usb@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 linux-mediatek@lists.infradead.org, Shayne Chen <shayne.chen@mediatek.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, linux-wireless@vger.kernel.org, 
 Xu Rao <raoxu@uniontech.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797586632; l=5717;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=PjdYA85gxYHyvLntwupG12bRZWDWxwYGFX2PGczaLnI=;
 b=URz98wEfu7IztLCQoe4jNKCLqMLiwFEiqD6w5cZ7vOXHv94QJax51NB02w/igZGmTI4imbQkQ
 Q4jVvBJqXENAs95QZcDYbseoJkG5hsNAy45IaCyl21OPj5hNWrlE64Y
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In mt792x-usb, a control request that times out marks the bus hung and
queues a USB reset of the device. Two things are missing:

  - Nothing limits the resets. A device that fails again after every
    probe is reset every time: 58 resets in 240 s on the MT7921U
    software model below, and they keep coming. Each one also resets
    the Bluetooth function of a combo device.
  - A transfer that fails with -EPROTO on a device that stays attached
    gets no reset. A vendor request that fails this way marks the
    device removed: no register access after that, and nothing resets
    it. An MCU command that fails this way returns the error at once,
    and so does every command after it while the endpoint keeps
    failing.

  1/3  limits the resets. A device that keeps failing gets three.
       Before the first and the second reset, the driver waits until
       the device has been bound for 10 s; before the third, for 60 s.
       Then the driver gives up: it prints one line, closes the
       interfaces and does not reset the device again. The count
       starts from zero when the USB core removes the device (at an
       unplug, for example), when mt792x-usb is loaded again, and when
       an error comes 10 minutes or more after the last reset.
  2/3  -EPROTO on a vendor request marks the bus hung and queues the
       reset
  3/3  -EPROTO on an MCU command does the same

The limit comes first because 2/3 and 3/3 add new paths to the reset:
with them and no limit, a device whose error comes back after every
probe would be reset every time, as it is today after a control
timeout. So 2/3 and 3/3 need 1/3.

Outside a test, I have not seen -EPROTO on an mt792x device that stays
attached. In every run with the patches here the error is injected: by
the modified dummy_hcd below, or, on one real MT7921AU, by a kretprobe
that replaced the return value of a request that worked. On real
adapters, -EPROTO on the command endpoint showed up twice, each time
after a test changed the state of the endpoint from the host side
(3/3's notes). The case for 2/3 and 3/3 is what the driver does when
the error does happen: no register access, or no command that works,
and nothing in the driver recovers from it. Today the log has one
line, or none.

The series needs two fixes that are posted on their own, because it
makes the faults they fix easier to reach:

  https://lore.kernel.org/all/20261217-b4-disp-38642e5c-v1-1-b15c52eff956@proton.me/
    wifi: mt76: mt7925: fail the hardware init when it stops on a
    hung bus
    (2/3 and 3/3 give mt7925u two more ways to mark the bus hung
    during the init)
  https://lore.kernel.org/all/20261218-b4-disp-4fdc6d7c-v1-1-1cd87a461e15@proton.me/
    wifi: mt76: mt7921, mt7925: do not fail a scheduled scan stop
    (1/3 closes the interfaces when it gives up, on a hung bus)

Tested with software models of the MT7921U and the MT7925U (raw_gadget
on dummy_hcd), under KASAN and lockdep. I built the mt76 directory
from the mt76 tree (github.com/nbd168/wireless, branch mt76) at
5b05cc15b1f4, with and without the patches, as modules for a 7.4-rc5
kernel made from wireless-next at cf8d283d5db6. USB core, cfg80211
and mac80211 are from wireless-next. A modified copy of dummy_hcd
fails chosen transfers with -EPROTO while the model stays attached.
Each patch's notes, below its --- line, give the before and after
results. W=1 and sparse print no compiler or sparse warning for the
mt76 directory, with or without the patches.

The "after" runs have the series and the two fixes above. The
scheduled-scan fix was there in an earlier form, which returned 0 only
for a device that was gone or whose bus was hung. The one run with a
scheduled scan has the posted form.

The runs marked (-) in the notes were made in earlier rounds, on
earlier versions of the series or on the tree without it, some under
KASAN without lockdep. What changed in the code after them: how 1/3
keeps its count and when it clears it, what the driver does when it
gives up (it now closes the interfaces), the type of the time since
the bind (64-bit jiffies), the log level of 2/3's line, and one more
check in the branch that 2/3 adds to __mt76u_vendor_request(). A (-)
run is given only where its result does not depend on that code. The
other runs on the models are on the patches as posted, under lockdep.

An earlier version of 2/3 was also run on one MT7921AU through QEMU
USB passthrough, on the mt76 tree at b46b0a6506b6, without lockdep.
2/3's notes say what was seen.

Not tested: the series on a real adapter. A 32-bit kernel. WoWLAN.

mt76x0u, mt76x2u and mt7663u keep their current handling of -EPROTO.
The RX path is not changed in any driver: an RX URB that completes
with -EPROTO is still dropped.

---
Bryam Vargas (3):
      wifi: mt76: mt792x: limit the USB resets of a device that keeps failing
      wifi: mt76: mt792x: mark the bus hung after -EPROTO on a vendor request
      wifi: mt76: mt792x: reset the USB device when an MCU command gets -EPROTO

 drivers/net/wireless/mediatek/mt76/mt76.h       |   1 +
 drivers/net/wireless/mediatek/mt76/mt7921/usb.c |   8 +
 drivers/net/wireless/mediatek/mt76/mt7925/usb.c |   8 +
 drivers/net/wireless/mediatek/mt76/mt792x.h     |   6 +-
 drivers/net/wireless/mediatek/mt76/mt792x_usb.c | 246 ++++++++++++++++++++++--
 drivers/net/wireless/mediatek/mt76/usb.c        |  13 ++
 6 files changed, 267 insertions(+), 15 deletions(-)
---
base-commit: 5b05cc15b1f4ca4dd7f0da47e94cc44f897455a5
change-id: 20261218-b4-disp-1d164c1d-69a704d9bb38

Best regards,
--  
Bryam Vargas <hexlabsecurity@proton.me>

