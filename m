From: Dickson Wu <dickson.wu@certik.com>
Date: Mon, 14 Dec 2026 02:45:18 +0000
Subject: [PATCH 6.1.y] ALSA: ice1712: Fix the card leak at probe error with
 the auto-cleanup
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-ice1712-61-v1-1-a226ef76dbe0@certik.com>
X-B4-Tracking: v=1; b=H4sIAD5YH2sC/0WNQQ7CMAwEv1L5jEud0iDxFcQhSQ01QgmKCwJV/
 TsJHDjuaHd2AeUsrHBoFsj8FJUUS6BNA2Fy8cIoY8lgOmPJ0A4lMO3JoCX0/UA0mJ58F6AM7pn
 P8vrKjmBbat9w+mF9+CuHuYpq0Ttl9NnFMFWkHMc5pRtWvv0fwLp+AIOrYhCgAAAA
X-Change-ID: 20261214-ice1712-61-b35115231b0c
To: stable@vger.kernel.org
Cc: vulab@iscas.ac.cn, tiwai@suse.de, linux-sound@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797216318; l=3236;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=GPPeBhlSA0NVh4qJQ1xhu29o2utYNkKXEW3N6o0QE6I=;
 b=oTjRWHokMFVvo73RxgRpkmfAV5nlSghhZo2sd3zpGyYiGCc5TBbHw6gmcAkJXDc1b4s0IHoPT
 KKCNsPQ8AhnB4cee8cGIZ1seOi2SzSOteeNz9ZiXdGBrqP9AnGNYsPq
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Haotian Zhang <vulab@iscas.ac.cn>

commit d736eba9c453fedce664fdf592c8b71ecff1932b upstream.

snd_ice1712_probe() performs multiple initialization steps after
snd_card_new(), but directly returns on failures from later steps
without releasing the ALSA card, causing resource leaks when
probing fails.

Use snd_devm_card_new() together with scope-based cleanup
via __free(snd_card_unref), and clear the card pointer after
successful registration to keep it alive.

Fixes: ca642da4b33d ("ALSA: ice1712: Allocate resources with device-managed APIs")
Suggested-by: Takashi Iwai <tiwai@suse.de>
Signed-off-by: Haotian Zhang <vulab@iscas.ac.cn>
Link: https://patch.msgid.link/20260820014117.14044-1-vulab@iscas.ac.cn
Signed-off-by: Takashi Iwai <tiwai@suse.de>
[ adapted to 6.1.y: use snd_card_free_on_error in the PCI probe wrapper ]
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
6.1.y lacks the snd_card cleanup helpers that the upstream fix and its
follow-up e6229c0402ea build on (6.6.y took both fixes with two core
prereqs, as c5c7c7b6cfae and a2047aff72ce5). This uses the
snd_devm_card_new() plus snd_card_free_on_error() wrapper that ice1724
already uses on 6.1.y, so every probe error after card creation ends in
snd_card_free(), which also covers the disconnect case the follow-up
fixed.

Tested on v6.1.194: allmodconfig W=1 build of sound/pci/ice1712/, base
vs patched, no new warnings. x86 QEMU/KVM guests booted on both
kernels. There was no Envy24 card, so the probe error paths were not
exercised.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.
---
 sound/pci/ice1712/ice1712.c | 14 ++++++++++----
 1 file changed, 10 insertions(+), 4 deletions(-)

diff --git a/sound/pci/ice1712/ice1712.c b/sound/pci/ice1712/ice1712.c
index ad21806591875..63494b1c032fc 100644
--- a/sound/pci/ice1712/ice1712.c
+++ b/sound/pci/ice1712/ice1712.c
@@ -2545,8 +2545,8 @@ static int snd_ice1712_create(struct snd_card *card,
 
 static struct snd_ice1712_card_info no_matched;
 
-static int snd_ice1712_probe(struct pci_dev *pci,
-			     const struct pci_device_id *pci_id)
+static int __snd_ice1712_probe(struct pci_dev *pci,
+			       const struct pci_device_id *pci_id)
 {
 	static int dev;
 	struct snd_card *card;
@@ -2561,8 +2561,8 @@ static int snd_ice1712_probe(struct pci_dev *pci,
 		return -ENOENT;
 	}
 
-	err = snd_card_new(&pci->dev, index[dev], id[dev], THIS_MODULE,
-			   sizeof(*ice), &card);
+	err = snd_devm_card_new(&pci->dev, index[dev], id[dev], THIS_MODULE,
+				sizeof(*ice), &card);
 	if (err < 0)
 		return err;
 	ice = card->private_data;
@@ -2670,6 +2670,12 @@ static int snd_ice1712_probe(struct pci_dev *pci,
 	return 0;
 }
 
+static int snd_ice1712_probe(struct pci_dev *pci,
+			     const struct pci_device_id *pci_id)
+{
+	return snd_card_free_on_error(&pci->dev, __snd_ice1712_probe(pci, pci_id));
+}
+
 #ifdef CONFIG_PM_SLEEP
 static int snd_ice1712_suspend(struct device *dev)
 {

---
base-commit: 4560fa720c48d7341a248bbd0d722db71ba6b421
change-id: 20261214-ice1712-61-b35115231b0c

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

