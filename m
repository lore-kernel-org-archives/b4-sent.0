From: Bryam Vargas <hexlabsecurity@proton.me>
Subject: [PATCH wireless-next 0/2] wifi: mt76: usb: add log lines for three
 silent failures
Date: Thu, 10 Dec 2026 16:31:37 -0500
Message-Id: <20261210-b4-disp-69ab6138-v1-0-a572347f8b6f@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMywrCMBAAf6Xs2YVsWoL6K+Ihj42uSCzZqoXSf
 zetx2GYWUC5CiucuwUqf0TlVRrQoYN49+XGKKkxWGMdWTIYBkyiI7qTD476I7J3fR5SoGgytGy
 snGXelxf4SuUnq2LheYLrX+s7PDhO2xbW9Qd9XUsygwAAAA==
X-Change-ID: 20261210-b4-disp-69ab6138-ea63f4db1c0f
To: Ryder Lee <ryder.lee@mediatek.com>, 
 Lorenzo Bianconi <lorenzo@kernel.org>, Felix Fietkau <nbd@nbd.name>
Cc: AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 linux-kernel@vger.kernel.org, Matthias Brugger <matthias.bgg@gmail.com>, 
 Shayne Chen <shayne.chen@mediatek.com>, 
 linux-arm-kernel@lists.infradead.org, linux-wireless@vger.kernel.org, 
 Sean Wang <sean.wang@mediatek.com>, linux-mediatek@lists.infradead.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796938297; l=3561;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=hyIdygb5P8M6VM+XDvDjWmghNZgrYJ1XJFNl2b4cxbM=;
 b=wfNlsFf+XYo6RHV3RplFGAin8YpkPTQb1eW0bK4NsnVvfPbyUMfa68uQZtq80mkiugv+EZADl
 h34Li+fiDt6DMlerxApF+xWzu2gCZ+14O1uA+C4S3IamnphNHdO2gfi
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Three failures on the USB side of mt76 leave no line in the log that
says what happened. 1/2 adds a line for two of them and 2/2 for the
third. There is no functional change.

1/2: when the rx resume or the DMA init fails in the USB chip reset of
mt7921u and mt7925u, no line names the step. The reset work prints
"chip reset failed", but only if all ten attempts fail.

2/2: when -EPROTO on a control request marks the device removed, the
mt76 USB core prints nothing. Outside the chip reset, this can happen
while the device is still attached, and then nothing in the log says
why the driver loses register access to it (second item below).

Tested on a model, not on hardware. The model is a user-space MT7921U
on raw_gadget and dummy_hcd. The tests ran in a VM with KASAN, on
wireless-next 59b2054f5e1d. Both raw_gadget and dummy_hcd carry test
changes. With the raw_gadget change, a request that the model ignores
times out on every try. With the dummy_hcd change, module parameters
fail one usb_submit_urb() (-ENOMEM) or one control request (-EPROTO).

I ran 31 tests with the series, each once, in one fresh boot: 30 probe,
chip reset and unplug tests, plus the idle interface test in 2/2's
notes. KASAN reported nothing. The only warning was the kthread_park()
one, in the first item below. The notes in each patch list its tests.
"Before" means wireless-next without the series. The model and the test
scripts are available on request.

This series does not depend on the mt792x USB teardown series [1]. I
also ran the 30 tests with this series on top of [1]. The same new
lines printed, the same number of times.

mt7925u gets the same two lines in 1/2. It was built, not run: the
model is an MT7921U.

The tests show two issues that this series does not fix:
- When the rx resume in the chip reset fails, mt76u_resume_rx() returns
  with the rx worker still parked. The next mt76u_stop_rx() parks it
  again, and kthread_park() warns (once per boot). Before and after,
  the warning shows up in the test that fails one usb_submit_urb() in
  the rx resume. YuanZhe Liu posted a fix for this [2]; it is not in
  wireless-next 59b2054f5e1d.
- Since commit f1b1e133a770 ("wifi: mt76: mt76u_vendor_request: Do not
  print error messages when -EPROTO"), -EPROTO on a control request
  marks the device removed. -EPROTO can also hit a request outside the
  chip reset, while the device stays attached. Then no later control
  request is sent (on mt7921u, MCU commands still go out), and no chip
  reset is queued. The idle interface test shows this with and without
  the series: in the 175 s after the error, no control request went
  out, and a chip reset asked for through debugfs did not run.

[1] https://lore.kernel.org/linux-wireless/20261210-b4-disp-8f62f040-v1-0-787a36f1a1dc@proton.me/
[2] https://lore.kernel.org/linux-wireless/20261031165103.2594-1-25031212351@stu.xidian.edu.cn/

---
Bryam Vargas (2):
      wifi: mt76: mt792x: log rx resume and DMA init failures in USB chip reset
      wifi: mt76: usb: print one line when -EPROTO marks the device removed

 drivers/net/wireless/mediatek/mt76/mt7921/usb.c | 10 ++++++++--
 drivers/net/wireless/mediatek/mt76/mt7925/usb.c | 10 ++++++++--
 drivers/net/wireless/mediatek/mt76/usb.c        | 12 +++++++++---
 3 files changed, 25 insertions(+), 7 deletions(-)
---
base-commit: 59b2054f5e1d7f845a07df1504977a05a0c34e8a
change-id: 20261210-b4-disp-69ab6138-ea63f4db1c0f

Best regards,
--  
Bryam Vargas <hexlabsecurity@proton.me>

