From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Mon, 07 Dec 2026 17:26:30 +0800
Subject: [PATCH] ALSA: usb-audio: qcom: Check all 16 bits of the card
 number
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-qc-offload-card-num-v1-1-3bb12cfb21d8@gmail.com>
X-B4-Tracking: v=1; b=H4sIAMV7FmsC/22MywrCMBBFf6XM2oEk2Aj+irjIY8ZGNNFJK0Lpv
 5vo1uW5nHtWqCSJKhyHFYReqaaSG+jdAGFy+UKYYmMwylhtlMVnwMJ8Ky5icBIxL3ckPRJHtoe
 9GqE9H0Kc3t/q6fzjuvgrhbmnuuFdJfTicpj69C/aFdi2Dw5n6teiAAAA
X-Change-ID: 20261206-qc-offload-card-num-e15efdf67405
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: Maoyi Xie <maoyixie.tju@gmail.com>, linux-sound@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796635589; l=1649;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=XS4+48nbU6lo8mrEQ1vh64asy8j4Q/Ub0GP30jXUypw=;
 b=qM6WjO6hbvIPYompzl+ux2pjZXfgpWqJTkjvwg7Pg0pjJF2N7ooC9SkPLRYtSjGN79/wmSOFg
 zqyQ6qbDS/PBnQ5GaHa1PgOc99cMlFbSwv3eG6T+97MGq3YzvJ3HtTQ
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

handle_uaudio_stream_req() stores the card field of usb_token in the u8
pcm_card_num and checks only that copy against SNDRV_CARDS.
prepare_qmi_response() indexes uadev[] with all 16 bits of the field. A
card field of 256 or more whose low byte names an offload card passes
the check and indexes uadev[] past its end. An unprivileged local
process can send such a request over AF_QIPCRTR.

Make pcm_card_num a u16, so that the check covers all 16 bits.

Found with a CodeQL-based static analysis tool that we are developing.
Reproduced in a userspace harness with AddressSanitizer and UBSan.
Not tested on hardware.

Fixes: 326bbc348298 ("ALSA: usb-audio: qcom: Introduce QC USB SND offloading support")
Cc: stable@vger.kernel.org
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
I can send the harness privately on request.
---
 sound/usb/qcom/qc_audio_offload.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/sound/usb/qcom/qc_audio_offload.c b/sound/usb/qcom/qc_audio_offload.c
index b7e17b14feb3..6172899505d6 100644
--- a/sound/usb/qcom/qc_audio_offload.c
+++ b/sound/usb/qcom/qc_audio_offload.c
@@ -1556,7 +1556,7 @@ static void handle_uaudio_stream_req(struct qmi_handle *handle,
 	int datainterval = -EINVAL;
 	int info_idx = -EINVAL;
 	struct intf_info *info;
-	u8 pcm_card_num;
+	u16 pcm_card_num;
 	u8 pcm_dev_num;
 	u8 direction;
 	int ret = 0;

---
base-commit: 9cef9067672e1bdd71b397264d03515ffed099f7
change-id: 20261206-qc-offload-card-num-e15efdf67405

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

