From: Zhongyuan Zhang <zhongyuan026@gmail.com>
Date: Tue, 08 Dec 2026 22:04:19 +0100
Subject: [PATCH] drm/msm/dp: stop audio before the link goes idle
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-upstream-dp-audio-order-v1-1-95a3565d0e47@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWM3QqDMAxGX0VyvTAt6H5eZewitnFmYJWkHYL47
 rPb5fn4ztnAWIUN7tUGyh8xmeMBzakCP1J8MUo4GFztusbVV8yLJWWaMCxIOciMswZWdLfh0ra
 N73wgOOxFeZD1V348/2y5f7NPJVcePRljrxT9WKbIazpPZIkV9v0LEVmBh5kAAAA=
X-Change-ID: 20261208-upstream-dp-audio-order-29f7551c6cda
To: Rob Clark <robin.clark@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, Sean Paul <sean@poorly.run>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 freedreno@lists.freedesktop.org, Zhongyuan Zhang <zhongyuan026@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796763866; l=2790;
 i=zhongyuan026@gmail.com; s=20261204; h=from:subject:message-id;
 bh=KtbQtd6J17v6n06trQBXnb23DyRIrWX3skO9E9tLJpw=;
 b=e9FpyVnO1FmfeCB+AsSNS7DkAT07GTQCtiOWswXpYm5ll7p/BgfMGFMQCl2zcmE6GUqz0X6Db
 F8E4wmiROKDBbO0eCBFd/QXkrk49KvYjwfQCQJ1UH8a7yaWtgXpHKld
X-Developer-Key: i=zhongyuan026@gmail.com; a=ed25519;
 pk=LXUzJruFhHk72kGUipnMzWjZmowP81WocjfgTfEt5CU=
X-Endpoint-Received: by B4 Relay for zhongyuan026@gmail.com/20261204 with auth_id=1741
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the display is disabled, msm_dp_display_disable_helper() idles the
main link (push_vcpf) and only then, from .atomic_post_disable(), tells
the audio side that the sink is gone and waits for the stream to stop.
On the Qualcomm DSPs that feed DisplayPort audio, the DSP's DisplayPort
port stalls as soon as the link is idle: stopping it then fails
("failed to stop APM port") and the DSP refuses the next start, so the
monitor stays silent after the display comes back (DPMS off/on, a mode
change) until the sound server restarts.

Signal the unplug and wait for the stream to stop before idling the
link, while the link still carries audio. The later call from
.atomic_post_disable() finds audio already disabled and does nothing.

Tested on the Xiaomi 13 Ultra (SM8550, DisplayPort over USB-C) with
next-20261207 and out-of-tree board support, together with "ASoC:
hdmi-codec: restart a running stream when the sink is plugged again",
with a tone playing on the monitor through PipeWire: DPMS off and on
now resumes playback on the monitor with no DSP errors; without this
change the DSP refuses to start the port again.

Assisted-by: Claude:claude-opus-5-5
Signed-off-by: Zhongyuan Zhang <zhongyuan026@gmail.com>
---
Companion to "ASoC: hdmi-codec: restart a running stream when the sink
is plugged again", sent to the ASoC list. With that patch alone, DPMS
off/on still left the DSP refusing to start the port; with both, DPMS
off/on, mode changes and suspend during playback all resume on the
monitor (next-20261207, SM8550). MST streams keep the old order: I have
no MST setup to test.

Based on next-20261207 (the MST series up to "add link_ready to manage
link-level operations" as applied to msm-next); the code touched here is
unchanged in the MST v10 posting.
---
 drivers/gpu/drm/msm/dp/dp_display.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/drivers/gpu/drm/msm/dp/dp_display.c b/drivers/gpu/drm/msm/dp/dp_display.c
index 3493cffb989a..99bd6eef646f 100644
--- a/drivers/gpu/drm/msm/dp/dp_display.c
+++ b/drivers/gpu/drm/msm/dp/dp_display.c
@@ -1626,6 +1626,10 @@ void msm_dp_display_disable_helper(struct msm_dp *msm_dp_display,
 	if (!(msm_dp_display->active_stream_mask & BIT(msm_dp_panel->stream_id)))
 		return;
 
+	/* let an open audio stream stop while the link still carries audio */
+	if (!msm_dp_display->mst_active)
+		msm_dp_display_audio_notify_disable(dp);
+
 	msm_dp_ctrl_push_vcpf(dp->ctrl, msm_dp_panel);
 	msm_dp_ctrl_mst_timeslot_setup(dp->ctrl, slots);
 	msm_dp_ctrl_mst_send_act(dp->ctrl, msm_dp_panel);

---
base-commit: 065bc586f60ad077f3887e9d1ebf3b8b9600aecf
change-id: 20261208-upstream-dp-audio-order-29f7551c6cda

Best regards,
--  
Zhongyuan Zhang <zhongyuan026@gmail.com>

