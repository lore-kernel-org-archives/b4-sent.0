From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:24:50 +0400
Subject: [PATCH 1/6] ASoC: codecs: aw88395_lib: Reset the profile info on
 each load
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-awinic-reprobe-v1-1-febeb9df7d6a@mbzuai.ac.ae>
References: <20261201-awinic-reprobe-v1-0-febeb9df7d6a@mbzuai.ac.ae>
In-Reply-To: <20261201-awinic-reprobe-v1-0-febeb9df7d6a@mbzuai.ac.ae>
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Weidong Wang <wangweidong.a@awinic.com>, 
 anish kumar <yesanishhere@gmail.com>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>
Cc: linux-sound@vger.kernel.org, Marco Giunta <marco_giunta@outlook.it>, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796153095; l=2110;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=3lyS+6kec0QRVzyHm02d+/C2aR963bYfKEth8kFmvyA=;
 b=YEc/aJbTiXM6DUGHPwgVlkwO7IaAy+e5ljOuy0tTKRDz+V95WhAUSM8C2KscbemDYxySdN5jy
 N9hBqZTn+rIAJs5J2876RakgCh37ydeZaiqfCRN2v9q0TSt2eXwyC2B
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

aw87390, aw88081, aw88166, aw88261 and aw88399 call
aw88395_dev_cfg_load() from their component probe, which runs again on
every card bind. The parsers add the profiles they find to
prof_info.count, but nothing sets the count back to 0 after the I2C
probe. On the second load the count is twice the number of profiles
and only the first half of the new prof_desc array is filled.

The profile control then lists the extra entries. With a v1 file their
names are NULL, so reading the control info dereferences a NULL
pointer. With a v0 file they have no register data, and after one of
them is selected the amplifier fails to start. The prof_desc and
prof_name_list arrays of the earlier load also stay allocated until
the I2C device goes away.

Free the arrays of an earlier load and reset the count at the start of
aw88395_dev_cfg_load(). For a v0 file prof_name_list points to the
static profile_name table, which is not freed.

Fixes: 028a2ae25691 ("ASoC: codecs: Add aw88261 amplifier driver")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 sound/soc/codecs/aw88395/aw88395_lib.c | 9 +++++++++
 1 file changed, 9 insertions(+)

diff --git a/sound/soc/codecs/aw88395/aw88395_lib.c b/sound/soc/codecs/aw88395/aw88395_lib.c
index 7d0cbd3574f1..e25d75030bb1 100644
--- a/sound/soc/codecs/aw88395/aw88395_lib.c
+++ b/sound/soc/codecs/aw88395/aw88395_lib.c
@@ -988,9 +988,18 @@ static int aw_dev_load_cfg_by_hdr_v1(struct aw_device *aw_dev,
 
 int aw88395_dev_cfg_load(struct aw_device *aw_dev, struct aw_container *aw_cfg)
 {
+	struct aw_prof_info *prof_info = &aw_dev->prof_info;
 	struct aw_cfg_hdr *cfg_hdr;
 	int ret;
 
+	/* Drop the result of an earlier load, the parsers start from zero */
+	devm_kfree(aw_dev->dev, prof_info->prof_desc);
+	prof_info->prof_desc = NULL;
+	if (prof_info->prof_name_list != profile_name)
+		devm_kfree(aw_dev->dev, prof_info->prof_name_list);
+	prof_info->prof_name_list = NULL;
+	prof_info->count = 0;
+
 	cfg_hdr = (struct aw_cfg_hdr *)aw_cfg->data;
 
 	switch (cfg_hdr->hdr_version) {

-- 
Git-157)

