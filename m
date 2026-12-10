From: Bryam Vargas <hexlabsecurity@proton.me>
Subject: [PATCH wireless-next 0/5] wifi: mt76: mt792x: stop deferred work
 before a USB device is freed
Date: Thu, 10 Dec 2026 03:44:19 -0500
Message-Id: <20261210-b4-disp-8f62f040-v1-0-787a36f1a1dc@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMzQrCMBAGX6Xs2YUkpPXnVaSHNvmiKxJLtmqh9
 N2NehyGmZUURaB0alYqeInKI1ewu4bCdcgXsMTK5IzrrLOGR89RdOJD6lwy3vA+2nD0rRk8Wqr
 ZVJBk+S3P9JaCO1Q5Y5mp/2t9jjeE+bulbfsAHYxiy4MAAAA=
X-Change-ID: 20261210-b4-disp-8f62f040-7d1c9450a4e5
To: Ryder Lee <ryder.lee@mediatek.com>, Felix Fietkau <nbd@nbd.name>, 
 Lorenzo Bianconi <lorenzo@kernel.org>
Cc: Hao Zhang <hao.zhang@mediatek.com>, 
 Shayne Chen <shayne.chen@mediatek.com>, Rong Yan <rong.yan@mediatek.com>, 
 linux-arm-kernel@lists.infradead.org, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Sean Wang <sean.wang@mediatek.com>, linux-mediatek@lists.infradead.org, 
 Matthias Brugger <matthias.bgg@gmail.com>, Leon Yen <leon.yen@mediatek.com>, 
 linux-kernel@vger.kernel.org, Nelson Yu <nelson.yu@mediatek.com>, 
 Mingyen Hsieh <mingyen.hsieh@mediatek.com>, linux-wireless@vger.kernel.org, 
 Deren Wu <deren.wu@mediatek.com>, 
 Devin Wittmayer <lucid_duck@justthetip.ca>, 
 Quan Zhou <quan.zhou@mediatek.com>, Viktor Pashaiev <w.paszajew@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796892259; l=6734;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=g7LyrELHTLXqB0l+ShswlDIReoa3l08ztdfgKwumitA=;
 b=z6kYo8kbPyfBdek6BslJoSsZd1p+Wtmt6GPsB4t41r3QCuCpcyDOK7xCWLAMf288udwTj86cT
 +XMsk7ySvtUAxusRWpS1S+vSVzqw0F0aoY++vgfNnoMYEGbYJEJp05+
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt792xu_disconnect() can free the device while work that the driver
queued is still pending. This happens when an MT7921U adapter is
unbound or unplugged while its fw is hung or is sending events. The
result is a UAF, most often in the timer or workqueue code. I have no
report of this from hardware: all of it was seen on a software model of
the adapter (below).

1/5 to 4/5 each stop work that is still pending at the free; 5/5 is
not a UAF fix:

  1/5  the chip reset work, and mac_work, which a chip reset starts
       again
  2/5  the coredump work
  3/5  scan_work and the remain-on-channel (ROC) timer, both armed by
       MCU events (mt7921u only)
  4/5  the USB reset work, which a failed control request queues again
       after it was cancelled
  5/5  the 1 to 2 s wait that an unplug spends on a device that is gone

On removal, mt7921e and mt7921s already stop the work that 1/5 to 3/5
stop. 4/5 and 5/5 have no PCIe or SDIO counterpart. 3/5 uses
mcu_events_stopped, the event gate from commit c5e22045ee33. That
commit is in wireless-next only, so the series is based on
wireless-next.

Order: 2/5 needs 1/5. The coredump work ends by calling mt792x_reset(),
which queues reset_work, and 1/5 disables that work. 5/5 has no Fixes
tag and has to come after 2/5: on unplug, the wait that it skips hides
the UAF that 2/5 fixes (note under 5/5).

The model is a user-space MT7921U on raw_gadget and dummy_hcd, in a VM
with KASAN. Both modules carry small test changes. The tests use the
raw_gadget change: it makes raw_gadget drop an unanswered SETUP when the
next one arrives, so a request that the model ignores times out on
every try.

The model answers enough for mt7921u to load its fw, to register and
to run a chip reset. In a test it stops answering, or it sends events
that the driver did not ask for, one every 20 ms. Then the driver is
unbound or the device is unplugged. kprobes on the work functions check
that each test reached its work. The model and the test scripts are
available on request.

  test  the model, then the teardown        wireless-next 59b2054f5e1d
   1    no answer to MCU commands; unbind   UAF, mac_work
   2    the same, ifdown; unbind 8 s later  UAF, mac_work
   3    coredump events; unplug             no splat
   4    coredump events; unbind             UAF, coredump work
   5    scan done events; unplug            no splat
   6    scan done events; unbind            UAF, scan_work
   7    ROC grants; unplug                  UAF, roc_work
   8    ROC grants; unbind                  UAF, roc_work
   9    fw assert; unbind                   UAF, coredump work
  10    fw assert; unplug                   no splat
  11    WiFi CPU stopped; unbind            no splat
  12    UHW requests not answered; unbind   UAF, USB reset work (*)

  (*) only with a 3 s delay added to the work (note under 4/5)

Each row is one run on each kernel: wireless-next, 1/5 to 4/5, and all
five patches (not test 12). Tests 4, 6, 8 and 9 were also repeated
without the series and with 1/5 to 4/5 (12, 8, 8 and 12 runs each) for
the page pool counts below. KASAN reports only once per boot and the
repeats share a boot, so they count pages and warnings only. In 9 and 10
(fw assert) the model sends coredump events. It stops answering MCU
commands and the normal register read and write requests. It still
answers the UHW requests that the WFSYS reset sends (mt792xu_uhw_rr(),
mt792xu_uhw_wr()). In 11 it sends no events and stops answering MCU
commands and every vendor request, UHW requests too.

No test gives a KASAN report with 1/5 to 4/5 (tests 1 to 12) or with all
five patches (tests 1 to 11). The only splat still seen is the "rx urb
mismatch" WARNING counted below; test 9 printed it with all five
patches. In the unplug tests (3, 5, 7 and 10), the WFSYS reset in
mt792xu_cleanup() starts with the wait that 5/5 skips. The reset returns
about 0.06 s after the "USB disconnect" line with all five patches, and
2.03 to 2.07 s after it with 1/5 to 4/5. Test 12 needs a test-only delay
in the driver and was not run with all five patches.

Without the series, the unbind tests that queue event skbs (4, 6 and 9)
leak them. Their pages, from an rx page pool, stay in flight:
page_pool_release_retry() reports 1 to 263 pages in 30 of 40 runs. By
test: 12 of 12 for test 4, 6 of 8 for test 6, 12 of 12 for test 9, and 0
of 8 for test 8, where no event is queued. With 1/5 to 4/5: 0 of 40. In
the same runs, mt76u_complete_rx() prints its "rx urb mismatch" WARNING
in 5 of the 40 with 1/5 to 4/5 (1 run of test 4, 4 runs of test 9) and
in 5 of the 40 without (5 runs of test 9).

One cost, from 1/5: in test 1 the unbind takes 6.1 s instead of 3.5 s
(note under 1/5).

Not changed by this series: on removal, mt7925u does not cancel
scan_work (mt7925u_disconnect() cancels only nan_deferred_work).
mt7925 has no event gate, so scan done events can arm scan_work until
mt792xu_cleanup() on unbind, as in test 6. The mt7925 ROC timer is less
exposed: a grant arms it only for a ROC that the driver requested. By
inspection, not run.

1/5, 2/5, 4/5 and 5/5 are in code that mt7925u shares. That code was
built for mt7925u and not run: the model is an MT7921U.

Earlier work: Viktor Pashaiev posted "wifi: mt76: harden mt792x USB
disconnect and prevent abort_roc deadlock" on 27 Sep [1]. It also
describes reset_work being queued again before the free, and guards
against it with MT76_REMOVED checks; 1/5 disables the work. In the
deadlock that it describes, mac_work holds dev->mt76.mutex while
mt76_unregister_device() runs. 1/5 disables mac_work before that call,
but I did not test the deadlock, and this series does not change
mt7921_abort_roc(). Viktor's patch got no reply and is not applied.

[1] https://lore.kernel.org/linux-wireless/20260927180415.1498019-1-w.paszajew@gmail.com/

---
Bryam Vargas (5):
      wifi: mt76: mt792x: disable reset_work and mac_work before USB unregister
      wifi: mt76: mt792x: cancel the coredump work on USB disconnect
      wifi: mt76: mt7921u: stop scan_work and the ROC timer before unregister
      wifi: mt76: mt792x: disable the USB reset work before the device is freed
      wifi: mt76: mt792x: do not wait for UDMA idle on a device that is gone

 drivers/net/wireless/mediatek/mt76/mt7921/usb.c | 24 +++++++++++++++++-
 drivers/net/wireless/mediatek/mt76/mt792x_usb.c | 33 +++++++++++++++++++------
 2 files changed, 49 insertions(+), 8 deletions(-)
---
base-commit: 59b2054f5e1d7f845a07df1504977a05a0c34e8a
change-id: 20261210-b4-disp-8f62f040-7d1c9450a4e5

Best regards,
--  
Bryam Vargas <hexlabsecurity@proton.me>

