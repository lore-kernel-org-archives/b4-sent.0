From: Suyuan Wang <shyckless@gmail.com>
Date: Fri, 11 Dec 2026 13:21:19 +0000
Subject: [PATCH v2] ASoC: soc-card: Finish the deferred resume work when
 unbinding the card
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-asoc-resume-finish-v2-1-a04dbaca2faf@gmail.com>
X-B4-Tracking: v=1; b=H4sIAM74G2sC/yXMQQqDMBBG4avIrB0wgUbpVaSLJP3VERolo1IQ7
 960XX6L905SZIHSvTop4xCVJRXYuqI4+TSC5VlMtrHOWGPY6xI5Q/cXeJAkOjFMaG6uDc75jkq
 4Zgzy/k37x9+6hxlx+57ouj4T+fC9dgAAAA==
X-Change-ID: 20261211-asoc-resume-finish-e1b0567b66a8
To: lgirdwood@gmail.com, broonie@kernel.org
Cc: perex@perex.cz, linux-kernel@vger.kernel.org, 
 linux-sound@vger.kernel.org, tiwai@suse.com
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796995278; l=3351;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=zeEBC8hO4wyxy2+kkeUxWVRm1T+vmwBG++n9xHdjMyI=;
 b=VyW7f+RPoRpY6DGm9olKzC4sdaF4Ilm85zj5I+//LphecTTzimexOWf6IfY8xmXdhE0p0YGJs
 R3lVDRA5ti3Ce+WyNLaU6+EcYDaUP68KZGsrhWuiaSeIYr646G/cqUe
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

snd_soc_resume() does the actual resume of an instantiated card in
card->deferred_resume_work:

	if (!schedule_work(&card->deferred_resume_work))

The work powers the card up, resumes the components, calls the machine
driver's resume_post callback and syncs DAPM. Nothing waits for it when
the card is unbound. snd_soc_card_unbind() calls the dai_link exit
callbacks, removes the components and frees the snd_card, so if the
card is unbound right after a system resume, while the work is still
queued or running, the work uses a card that is being torn down and a
snd_card that has been freed.

In snd_soc_card_unbind(), before tearing down the card's resources,
flush the work so that a pending resume completes and the components
are no longer marked suspended, and then disable it. snd_soc_resume()
does not hold client_mutex, so it can still queue the work after
card->instantiated is cleared, and disabling the work turns such a late
schedule_work() into a no-op. Do this only for an instantiated card,
since the work is initialized when the card is bound, which also
enables it again on the next bind.

Found while looking into Sashiko's review of the rt5651 jack detection
teardown.

Fixes: 6ed2597883b1 ("ALSA: ASoC: Don't block system resume")
Cc: stable@vger.kernel.org
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Changes in v2:
- Flush the work instead of cancelling it, so that suspended
  components still get resumed before they are removed, and disable it
  afterwards so that an unlocked snd_soc_resume() can't queue it again
  (Sashiko).
- Rename the helper to snd_soc_card_resume_finish() to match.

v1: https://lore.kernel.org/all/20261210-asoc-resume-cancel-v1-1-4c18ec211ad4@gmail.com/

Compile tested on x86_64 (W=1 and sparse, no new warnings). The race
comes from reading the code; I haven't reproduced it.
---
 sound/soc/soc-card.c | 14 ++++++++++++++
 1 file changed, 14 insertions(+)

diff --git a/sound/soc/soc-card.c b/sound/soc/soc-card.c
index e858e91aee40..cbe4703c5398 100644
--- a/sound/soc/soc-card.c
+++ b/sound/soc/soc-card.c
@@ -97,8 +97,15 @@ static void snd_soc_card_resume_init(struct snd_soc_card *card)
 	/* deferred resume work */
 	INIT_WORK(&card->deferred_resume_work, snd_soc_card_resume_deferred);
 }
+
+static void snd_soc_card_resume_finish(struct snd_soc_card *card)
+{
+	flush_work(&card->deferred_resume_work);
+	disable_work_sync(&card->deferred_resume_work);
+}
 #else
 static inline void snd_soc_card_resume_init(struct snd_soc_card *card) { }
+static inline void snd_soc_card_resume_finish(struct snd_soc_card *card) { }
 #endif /* CONFIG_PM_SLEEP */
 
 static void snd_soc_card_fill_dummy_dai(struct snd_soc_card *card)
@@ -893,6 +900,13 @@ void snd_soc_card_unbind(struct snd_soc_card *card, bool reuse)
 	if (snd_soc_card_is_instantiated(card)) {
 		card->instantiated = false;
 
+		/*
+		 * Let pending resume work finish, so that the components are
+		 * resumed, and keep snd_soc_resume() from queueing it again
+		 * before tearing down the card and its components.
+		 */
+		snd_soc_card_resume_finish(card);
+
 		snd_soc_remove_device_links(card);
 
 		snd_soc_card_cleanup_resources(card);



