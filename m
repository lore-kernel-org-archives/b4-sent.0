From: Bin Kong <0x200kb@gmail.com>
Date: Sun, 27 Dec 2026 02:11:16 +0800
Subject: [PATCH] ASoC: qdsp6: q6routing: Serialize q6routing_stream_close()
 with routing lock
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-lumia-11-q6routing-close-lock-v1-1-7f025e6dd1b6@gmail.com>
X-B4-Tracking: v=1; b=H4sIAEMDMGsC/yXMwQ7CIAwA0F9ZeraJEEXirxgPWOusIjg6liXL/
 l3U47u8BZSLsMKxW6DwJCo5NZhNB3QPqWeUazPYrXXG2gPG+pKAxuDgSq6jpB4pZmWMmZ7onQ+
 eye1p56Ad78I3mX//6fy31suDafymsK4fakYiVIEAAAA=
X-Change-ID: 20261227-lumia-11-q6routing-close-lock-868a8ec65c46
To: Srinivas Kandagatla <srini@kernel.org>, Takashi Iwai <tiwai@suse.com>, 
 Jaroslav Kysela <perex@perex.cz>, Mark Brown <broonie@kernel.org>, 
 Liam Girdwood <lgirdwood@gmail.com>
Cc: linux-kernel@vger.kernel.org, linux-sound@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, stable@vger.kernel.org, 
 Bin Kong <0x200kb@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798308676; l=2208;
 i=0x200kb@gmail.com; s=lumia-b4; h=from:subject:message-id;
 bh=LO/jl8iNOS5oR+hjsnA8dLS+/LijbLDST/mJCWI6C7E=;
 b=K0FfuPCQTrafVR6HvmSGNMev1C+1A7N0elM5qrQ9ETrapZra7brquVcXe/27vRrW9cJ4gDKoe
 cRGpotqkH7bDpemu+Q21FMn8yFT3KSs22iXZ1DIKYdm841+s1LJR0vK
X-Developer-Key: i=0x200kb@gmail.com; a=ed25519;
 pk=JxrXstI7t0Ch0PtgQy9T7B6frkqCxfLPD8H4RK9kxxU=
X-Endpoint-Received: by B4 Relay for 0x200kb@gmail.com/lumia-b4 with auth_id=1779
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

q6routing_stream_open() verifies that routing_data is non-NULL and holds
routing_data->lock while mutating session->fedai_id, session->copps[],
and session->copp_map. q6routing_stream_close() checks neither
routing_data nor routing_data->lock before traversing sessions, calling
q6adm_close(), and clearing session->copps[], session->copp_map, and
session->fedai_id, allowing concurrent open/close paths to race on the
same session entry.

Check routing_data and hold routing_data->lock across
q6routing_stream_close().

Tested on Nokia Lumia 1020 (MSM8960 QDSP6 audio).

Fixes: e3a33673e845 ("ASoC: qdsp6: q6routing: Add q6routing driver")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Kong <0x200kb@gmail.com>
---
Base: linux-next (next-20261221)

Tool disclosure: an AI coding assistant assisted with auditing QDSP6
routing concurrency during audio playback/teardown and drafting this
patch; verified on real MSM8960 QDSP6 hardware (Nokia Lumia 1020 RM-875)
running Linux 6.12 and rebased onto linux-next (next-20261221).
---
 sound/soc/qcom/qdsp6/q6routing.c | 9 ++++++++-
 1 file changed, 8 insertions(+), 1 deletion(-)

diff --git a/sound/soc/qcom/qdsp6/q6routing.c b/sound/soc/qcom/qdsp6/q6routing.c
index 5e532b833..a0632ef91 100644
--- a/sound/soc/qcom/qdsp6/q6routing.c
+++ b/sound/soc/qcom/qdsp6/q6routing.c
@@ -481,9 +481,15 @@ void q6routing_stream_close(int fedai_id, int stream_type)
 	struct session_data *session;
 	int idx;
 
+	if (!routing_data)
+		return;
+
+	mutex_lock(&routing_data->lock);
 	session = get_session_from_id(routing_data, fedai_id);
-	if (!session)
+	if (!session) {
+		mutex_unlock(&routing_data->lock);
 		return;
+	}
 
 	for_each_set_bit(idx, &session->copp_map, MAX_COPPS_PER_PORT) {
 		if (session->copps[idx]) {
@@ -494,6 +500,7 @@ void q6routing_stream_close(int fedai_id, int stream_type)
 
 	session->fedai_id = -1;
 	session->copp_map = 0;
+	mutex_unlock(&routing_data->lock);
 }
 EXPORT_SYMBOL_GPL(q6routing_stream_close);
 

---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261227-lumia-11-q6routing-close-lock-868a8ec65c46

Best regards,
--  
Bin Kong <0x200kb@gmail.com>

