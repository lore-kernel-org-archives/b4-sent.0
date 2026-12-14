From: Bryam Vargas <hexlabsecurity@proton.me>
Subject: [PATCH mt76 0/2] wifi: mt76: usb: two fixes on top of the RX
 series
Date: Mon, 14 Dec 2026 11:56:20 -0500
Message-Id: <20261214-b4-disp-1d84e865-v1-0-268c582a7712@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQqDMBAAvyJ77kI2xih+pXjQZG23UJWsiiD+v
 Wl7nIGZE5STsEJbnJB4F5V5ykC3AsKznx6MEjODNdaTJYeDwyi6IMXGceMrdGx6Q2NlQllDzpb
 Eoxy/5R3ea+2h+1vdhheH9XuD6/oABe3uLnoAAAA=
X-Change-ID: 20261214-b4-disp-1d84e865-4e0a01f50c37
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>
Cc: AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Quan Zhou <quan.zhou@mediatek.com>, Shayne Chen <shayne.chen@mediatek.com>, 
 Sean Wang <sean.wang@mediatek.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 Mingyen Hsieh <mingyen.hsieh@mediatek.com>, 
 Leon Yen <leon.yen@mediatek.com>, Cheng Wen <wencheng@xidian.edu.cn>, 
 linux-wireless@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 Peter Chiu <chui-hao.chiu@mediatek.com>, Hao Zhang <hao.zhang@mediatek.com>, 
 Bin Yu <byu@xidian.edu.cn>, linux-mediatek@lists.infradead.org, 
 YuanZhe Liu <25031212351@stu.xidian.edu.cn>, 
 Deren Wu <deren.wu@mediatek.com>, linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797267381; l=4640;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=fOXiEH4YHeE8z8Ov9s8mikh8kCHwxbe2RYwLpHUyLio=;
 b=Vl9XWf+/RphQKjts09K0hdNLgt1G+DGRGHLlRysDCNxkimexXSR1LnaA4hNGnIiR28Ifda1U8
 ziXFlAt2GhBAUNYrpHDY1BN28Y8sAsHw5ujywy2+XnMTSpAhYS1hqIC
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These two grew out of changes I made to v1 of the USB RX series [1]
for a v2. v1 is now in the mt76 tree, so they are based on it (mt76
b46b0a6506b6):

  1/2  no RX after a system sleep, when the suspend command to the
       chip failed. The bug is older than the series. Since the series
       added the retry timer, mt76u_resume_rx() can also set the timer
       up while it is pending, if no stop comes before the call [2]
  2/2  the retry timer runs both RX queues, and it is armed again for
       the next tick as long as the submit is refused [2]

I would like a review of these two before they are applied. v1 went
into the mt76 tree about three hours after I sent it, with no reply
on the list, and it was not complete: Sashiko's review of it [2]
pointed at a call I had missed, mt76u_resume_rx() with no stop before
it. That call has an older bug of its own, which 1/2 fixes.

Tested on mt76 0519add28b3a, on a software model of the MT7921U
(raw_gadget on dummy_hcd) under KASAN. Test-only hooks in mt76-usb
return an error instead of chosen usb_submit_urb() calls, kill the RX
URBs, call mt76u_stop_rx() and mt76u_resume_rx(), or delay the setup
of the main queue. For the system sleep, the VM is put to sleep with
pm_test set to "devices". A modified copy of dummy_hcd keeps the port
connected through the sleep, the model's process is not frozen, and
the model does not answer the suspend command. Each patch's note,
below its --- line, gives the before and after results. With every mt76
driver built as a module (139 objects, x86_64), the mt76 directory
compiles with W=1 and passes sparse (C=2) without a warning, before
and after.

The tests ran before the mt76 tree moved to b46b0a6506b6. The two
patches are rebased on it with no change. Seven of the cases in the
notes were run again there: for 1/2, the system sleep, the two stops
and the failed sixth submit; for 2/2, the 10 s of -EAGAIN, the early
refusals, the MCU queue before the main queue, and the 300 refused
submits. The results are the same. In the 10 s case, the patches again
give 210 refused submits and 0 wake-ups of the rx worker; without
them, the counts are 5099 and 4975. The W=1 and sparse check was run
again there on a stack of these two and five other mt76 fixes, also
without a warning.

An earlier form of the two was tested as part of that v2 on
wireless-next cf8d283d5db6, with more cases than here: more submit
errors (-EPERM, and a real allocation failure from failslab), an
unbind while every submit is refused, and a resume that fails inside
the driver's chip reset. Those cases were not run again on the mt76
tree. In that form, 2/2 doubled the delay on every refused submit.
Here it does so only for the first one after a run of the timer, and
the note in 2/2 has the case that shows the difference.

Not tested: a real adapter under these failures; mt7925u, mt7663u,
mt76x0u and mt76x2u, which share this code and were checked by reading
only.

2/2 does not apply without 1/2.

1/2 rewrites mt76u_resume_rx(), and so does "wifi: mt76: usb: re-enable
the rx worker when resuming fails" (v2, 31 Oct) [3]. That patch got
there first on two of the failures that 1/2 handles: a resume that
fails leaves the rx worker parked, and it leaves the MCU queue's URBs
poisoned when the main queue is the one that fails. That patch
unpoisons and submits every queue, keeps the first error and unparks
the worker. 1/2 goes the other way when a submit fails: it poisons the
URBs again and leaves RX stopped as a whole. It also remembers that RX
is stopped, so the next mt76u_stop_rx() does nothing and the next
mt76u_resume_rx() starts over. That patch does not apply cleanly to
the mt76 tree anymore: git am needs -3 for it there, and on top of 1/2,
it conflicts.

[1] https://lore.kernel.org/all/20261213-b4-disp-dc649372-v1-0-3dd14fffb92b@proton.me/
[2] https://sashiko.dev/#/patchset/20261213-b4-disp-dc649372-v1-0-3dd14fffb92b@proton.me?part=4
[3] https://lore.kernel.org/all/20261031165103.2594-1-25031212351@stu.xidian.edu.cn/

---
Bryam Vargas (2):
      wifi: mt76: usb: do not unpoison RX URBs that were not poisoned
      wifi: mt76: usb: back off the RX retry timer and run only the refused queue

 drivers/net/wireless/mediatek/mt76/mt76.h |  4 ++
 drivers/net/wireless/mediatek/mt76/usb.c  | 91 ++++++++++++++++++++++++++-----
 2 files changed, 82 insertions(+), 13 deletions(-)
---
base-commit: b46b0a6506b6880c791b38c115ee236fcba2d65d
change-id: 20261214-b4-disp-1d84e865-4e0a01f50c37

Best regards,
--  
Bryam Vargas <hexlabsecurity@proton.me>

