From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Date: Sun, 06 Dec 2026 19:52:50 +0100
Subject: [PATCH] ASoC: qcom: audioreach: Fix payload_size in
 audioreach_shmem_set_media_format()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-audioreach-shmem-payload-size-v1-1-9a61f46e9bb2@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAGvFWsC/yXMwQ6CMAwA0F8hPduELWaiv2I81K2wEmFkFaMS/
 t0Jx3d5CyhnYYVLtUDml6ikscAcKvCRxo5RQjHY2jpja4c0B0mZyUfUOPCAE30eiQKqfBk5mOb
 YGHc6UwvlmDK38t7+6223zvee/fOfwrr+AKWRcwGBAAAA
X-Change-ID: 20261206-audioreach-shmem-payload-size-ed18481679af
To: Srinivas Kandagatla <srini@kernel.org>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796583171; l=2095;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=/8Wg//pqlEOHh47au4BhEwHoxxSnMWZCmcbdRdyvqPg=;
 b=pUXbLNxOB7cP9aX+cTIf3+Je0E5RX7/m1gXOWad88h4v4EuKxxukLpR04GZ+wt8/yYN0JUTbw
 xTljFBVhai4Cwggt0FVWDxdgMTJmaA82pUXX/Bsoo6/BkNlrTrxi2wj
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In audioreach_shmem_set_media_format(), payload_size includes
APM_MODULE_PARAM_DATA_SIZE and 8-byte alignment padding from
APM_SHMEM_FMT_CFG_PSIZE(num_channels). While param_data->param_size
subtracts APM_MODULE_PARAM_DATA_SIZE, header->payload_size sets
payload_size - sizeof(*header), leaving APM_MODULE_PARAM_DATA_SIZE and
alignment padding in the inner media format length so it exceeds
param_data->param_size.

Compute header->payload_size with struct_size(cfg, channel_mapping,
num_channels) so it matches the exact PCM media format payload size.

Fixes: 25ab80db6b13 ("ASoC: qdsp6: audioreach: add module configuration command helpers")
Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
---
Verified on Qualcomm SM8750 (OnePlus Pad 3) against C.28 ADSP AudioReach
PCM playback.

Tooling note: patch formatting, upstream linux-next verification, and
changelog drafting were assisted by Antigravity (Gemini 4 Neon).
---
 sound/soc/qcom/qdsp6/audioreach.c | 8 ++++----
 1 file changed, 4 insertions(+), 4 deletions(-)

diff --git a/sound/soc/qcom/qdsp6/audioreach.c b/sound/soc/qcom/qdsp6/audioreach.c
index 5b5289bf6..d439e2ba3 100644
--- a/sound/soc/qcom/qdsp6/audioreach.c
+++ b/sound/soc/qcom/qdsp6/audioreach.c
@@ -1278,12 +1278,12 @@ static int audioreach_shmem_set_media_format(struct q6apm_graph *graph,
 
 	header = p;
 	if (mcfg->fmt == SND_AUDIOCODEC_PCM) {
-		header->data_format = DATA_FORMAT_FIXED_POINT;
-		header->fmt_id =  MEDIA_FMT_ID_PCM;
-		header->payload_size = payload_size - sizeof(*header);
-
 		p = p + sizeof(*header);
 		cfg = p;
+
+		header->data_format = DATA_FORMAT_FIXED_POINT;
+		header->fmt_id = MEDIA_FMT_ID_PCM;
+		header->payload_size = struct_size(cfg, channel_mapping, num_channels);
 		cfg->sample_rate = mcfg->sample_rate;
 		cfg->bit_width = mcfg->bit_width;
 		cfg->alignment = PCM_LSB_ALIGNED;

---
base-commit: 29beb21c21ada7207692b2d69fc58dcd15dab6e9
change-id: 20261206-audioreach-shmem-payload-size-ed18481679af

Best regards,
--  
Lorenzo Golluscio <gollusciolorenzo@gmail.com>

