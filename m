From: Bryam Vargas <hexlabsecurity@proton.me>
Subject: [PATCH mt76 0/4] wifi: mt76: LED, page pool and USB reset fixes
Date: Mon, 14 Dec 2026 11:57:51 -0500
Message-Id: <20261214-b4-disp-5716648d-v1-0-1a1f97cb997e@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMwQ6CMBAFf4W8s5vYUhf0V4yHQlddE5F00ZAQ/
 p2qx5lkZoFJVjGcqgVZPmr6Ggq4XYX+HoebkKbC8HvPzrtAXaCkNtKhccyhTSRHDlFaqevIKNm
 Y5arzb3nGc2oYl7+1d/eQfvresK4bTNKYtXoAAAA=
X-Change-ID: 20261214-b4-disp-5716648d-e964ae8e33a6
To: Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>, Felix Fietkau <nbd@nbd.name>
Cc: linux-arm-kernel@lists.infradead.org, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 linux-kernel@vger.kernel.org, Rosen Penev <rosenp@gmail.com>, 
 linux-mediatek@lists.infradead.org, linux-wireless@vger.kernel.org, 
 Shayne Chen <shayne.chen@mediatek.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 Sean Wang <sean.wang@mediatek.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797267471; l=4076;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=C68qKcQEEOBUrf4WrsKt20fU0eZP6Ew3HBSFUT7jG8A=;
 b=2eNpBb5Gr+cNuLVTL/9hwE6r5pIeyeSVim6cqhjr1TyIViTzDrF2z6YBUcBXg4uUfce22g5Rm
 q07SiDwpojnAIbgP8gm31AO4nkLO0QhKoDd2/rcCafUK7fy1M8V3xDZ
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Four fixes on the mt76 tree (b46b0a6506b6). They came out of reviewing
and testing the USB RX series [1] and the USB teardown series [2]:

  1/4  when ieee80211_register_hw() fails, the LED class device is
       freed while it is still registered
  2/4  a USB RX queue's page pool leaks when the entry array cannot be
       allocated
  3/4  mt792x USB: a device reset queued during a system sleep can be
       lost, and then the device does not come back
  4/4  on a hung USB bus, MCU commands are still sent, each can wait
       3 s for an answer, and the init work goes through all its tries

1/4 and 2/4 stand alone. 4/4 should go in only after 3/4. With 4/4,
the resume callback returns at once on a hung bus. The reset that the
callback queued then gets the device lock and unbinds the driver while
the system is still resuming. With 3/4, that reset waits for the end
of the sleep.

For mt76x2u and mt76x0u, the tree keeps a reset out of the resume in
another way: a failed resume sets needs_binding, and their control
request timeout handler queues no reset while the resume callback runs
("wifi: mt76: mt76x2u, mt76x0u: rebind the driver when resume fails").
3/4 keeps the USB device reset that mt792x uses and makes it wait for
the end of the sleep.

Tested on mt76 0519add28b3a, with a software model of the MT7921U
(raw_gadget on dummy_hcd) under KASAN. Each patch was run alone, and
the four were run together, stacked with the two RX follow-ups ("wifi:
mt76: usb: two fixes on top of the RX series"). For each patch, a test
build that undoes or narrows the fix with one edit was also run, to
see the test fail. The allocation failures in 1/4 and 2/4 come from
failslab with its stack filter. For the system sleep tests, the VM is
suspended with pm_test set to "devices". A modified copy of dummy_hcd
keeps the port connected through the sleep, the model's process is not
frozen, and the model stops answering at a chosen point. Each patch's
notes, below its --- line, give the before and after results. With
every mt76 driver built as a module (139 objects, x86_64), the mt76
directory compiles with W=1 and passes sparse (C=2) without a warning,
before and after the series.

The tests ran before the mt76 tree moved to b46b0a6506b6. The four
patches are rebased on it with no change. The main cases in the four
notes were run again there: the LED after a failed
ieee80211_register_hw(), the allocation sweep, the three system sleep
cases and the two hung-bus cases. "After" in these runs is the four
stacked with the two RX follow-ups and with "wifi: mt76: usb: keep MCU
queue frames off the main RX list"; no patch was run alone there. The
results are the same. The W=1 and sparse check was run again there on
that stack, also without a warning.

Not tested: a real adapter under these failures. mt7921u sets no LED
callback, so 1/4 was run with a test-only one set in mt7921u_probe();
the drivers that do register an LED were checked by reading only. For
3/4 and 4/4, mt7925u shares the code and was checked by reading only.

[1] https://lore.kernel.org/all/20261213-b4-disp-dc649372-v1-0-3dd14fffb92b@proton.me/
[2] https://lore.kernel.org/all/20261210-b4-disp-8f62f040-v1-0-787a36f1a1dc@proton.me/

---
Bryam Vargas (4):
      wifi: mt76: unregister the LED when ieee80211_register_hw() fails
      wifi: mt76: usb: destroy the page pool when the RX entry allocation fails
      wifi: mt76: mt792x: do not reset the USB device during a system sleep
      wifi: mt76: do not send MCU commands on a hung USB bus

 drivers/net/wireless/mediatek/mt76/mac80211.c   | 10 ++++++++--
 drivers/net/wireless/mediatek/mt76/mcu.c        |  3 ++-
 drivers/net/wireless/mediatek/mt76/mt792x_usb.c |  9 +++++++--
 drivers/net/wireless/mediatek/mt76/usb.c        |  5 ++++-
 4 files changed, 21 insertions(+), 6 deletions(-)
---
base-commit: b46b0a6506b6880c791b38c115ee236fcba2d65d
change-id: 20261214-b4-disp-5716648d-e964ae8e33a6

Best regards,
--  
Bryam Vargas <hexlabsecurity@proton.me>

