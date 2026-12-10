From: Suyuan Wang <shyckless@gmail.com>
Date: Thu, 10 Dec 2026 11:51:01 +0000
Subject: [PATCH] ASoC: soc-card: Cancel the deferred resume work when
 unbinding the card
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-asoc-resume-cancel-v1-1-4c18ec211ad4@gmail.com>
X-B4-Tracking: v=1; b=H4sIACSSGmsC/yXMQQrCQAxG4auUrA3MBKviVcTFmP7ViE5lYqVQe
 veOuvwW783kKAanYzNTwcfchlwRNw3pLeUr2LpqkiC7KDFw8kG5wMcnWFNWPDj0rSTZbw9dG6m
 Gr4Lept/0dP7bx8sd+v6eaFlWFHZQkHYAAAA=
X-Change-ID: 20261210-asoc-resume-cancel-0f52a2748d51
To: broonie@kernel.org, lgirdwood@gmail.com
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 perex@perex.cz, tiwai@suse.com
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796903460; l=2597;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=knOimejFWlPdpf3pfhvaKaPC2Fwo85zffayAUTEddVM=;
 b=+Z+bPcorqg7OKYxNpsIYFWycHRSCaktKuL4Sd4iJolM/qY4e0jr9bR1PW1pzQwCCpO4La7Cyg
 GVhNp3UNRy1CqbK3iAl2zpLyq49xhqhxL2sgngh4IY5exUoyqKYCtC8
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

Cancel pending deferred resume work and wait for any running instance
in snd_soc_card_unbind(), before tearing down the card's resources.
Do this after clearing card->instantiated and only for an instantiated
card, since the work is initialized during card binding.

Found while looking into Sashiko's review of the rt5651 jack detection
teardown.

Fixes: 6ed2597883b1 ("ALSA: ASoC: Don't block system resume")
Cc: stable@vger.kernel.org
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Compile tested on x86_64 (W=1 and sparse, no new warnings). The race
comes from reading the code; I haven't reproduced it.
---
 sound/soc/soc-card.c | 12 ++++++++++++
 1 file changed, 12 insertions(+)

diff --git a/sound/soc/soc-card.c b/sound/soc/soc-card.c
index e858e91aee40..927e87d7fe3f 100644
--- a/sound/soc/soc-card.c
+++ b/sound/soc/soc-card.c
@@ -97,8 +97,14 @@ static void snd_soc_card_resume_init(struct snd_soc_card *card)
 	/* deferred resume work */
 	INIT_WORK(&card->deferred_resume_work, snd_soc_card_resume_deferred);
 }
+
+static void snd_soc_card_resume_cancel(struct snd_soc_card *card)
+{
+	cancel_work_sync(&card->deferred_resume_work);
+}
 #else
 static inline void snd_soc_card_resume_init(struct snd_soc_card *card) { }
+static inline void snd_soc_card_resume_cancel(struct snd_soc_card *card) { }
 #endif /* CONFIG_PM_SLEEP */
 
 static void snd_soc_card_fill_dummy_dai(struct snd_soc_card *card)
@@ -893,6 +899,12 @@ void snd_soc_card_unbind(struct snd_soc_card *card, bool reuse)
 	if (snd_soc_card_is_instantiated(card)) {
 		card->instantiated = false;
 
+		/*
+		 * Cancel pending resume work and wait for any running instance
+		 * before tearing down the card and its components.
+		 */
+		snd_soc_card_resume_cancel(card);
+
 		snd_soc_remove_device_links(card);
 
 		snd_soc_card_cleanup_resources(card);



