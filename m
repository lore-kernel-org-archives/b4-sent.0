From: Alexandre Rapaille <alexandre@rapaille.org>
Subject: [PATCH v2 0/4] media: iris: fix Gen1 decoder drains and unneeded
 restarts
Date: Thu, 24 Dec 2026 11:52:09 +0100
Message-Id: <20261224-iris-gen1-seq-unchanged-v2-0-82cafe095ddd@rapaille.org>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAFn5LGsC/4WOQQ6CMBBFr0K6doxtBRJX3sOwKGWAMaSFDhAN4
 e62cACX7+fPm78JxkDI4pFtIuBKTN5FUJdM2N64DoGayELdVCGV0kCBGDp0EhgnWNzZasCgLXN
 l77kulIjXY8CWPof5VZ3MS/1GOyddatSGEepgoiJFi/MTHFn8I1OhJ559+B7bVplE/2esEiTox
 hgt27bMJT6DGQ0NA1596ES17/sPCtNnbfQAAAA=
X-Change-ID: 20261223-iris-gen1-seq-unchanged-aec752c45362
To: Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, Bryan O'Donoghue <bod@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Hans Verkuil <hverkuil@kernel.org>, 
 Stefan Schmidt <stefan.schmidt@linaro.org>
Cc: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, linux-media@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, Alexandre Rapaille <alexandre@rapaille.org>, 
 stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798109530; l=2832;
 i=alexandre@rapaille.org; s=20261217; h=from:subject:message-id;
 bh=frhUZpx1K/A2Pzo77rKWxjMdXomMG78mHzmxpbrJNzM=;
 b=TJKwjAcxoWrroDOh8mHcY8WaJHlOQVez4q1DVn6UCdH4NJAH3OzwpogPvK7cwSl0SMaLnknMK
 5S1VZOBErvlA5e3e5YbXiQLtcUs3Kbf2//8wM/yJLgGP4BLS2Ciel7W
X-Developer-Key: i=alexandre@rapaille.org; a=ed25519;
 pk=SaLC/j5p+yNXMkrUy/JE8hQ/gRhbC7dbu+v3DWxafn8=
X-Endpoint-Received: by B4 Relay for alexandre@rapaille.org/20261217 with auth_id=1906
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Patch 4 is v1. In the middle of a video the Gen1 firmware may report a new
sequence when nothing really changed. The driver now just sends CONTINUE,
without a flush. Before that, a 1280x720 VP9 video crashed the firmware
after 3 frames on the Arduino UNO Q.

While testing it, I found that videos played back to back (STOP, START,
next video) fail too:

- The firmware is done with the second video, but the driver doesn't send a
  LAST buffer, so the client waits forever (patch 1).
- The driver flushes and gets the DPBs back, but never sends them again, so
  the firmware can't decode the next video (patch 2).
- A video queued before START reaches the firmware during the flush, and
  frames get lost (patch 3).

Patch 4 needs the other three: on top of Dmitry's series [1], it alone
turned lost frames into a stall in that case.

Tested on the UNO Q only, on next-20261221. Videos played back to back
failed every time and now pass 28 out of 28. Some other drain cases still
fail as before, for example VP9 when the client ends the drain by
restarting the capture queue.

Dmitry, this overlaps with your series [1]. I can rebase on it if you
prefer.

[1] https://lore.kernel.org/r/20261218-iris-gen1-fixes-v2-0-5eaaf1d8b652@oss.qualcomm.com

Signed-off-by: Alexandre Rapaille <alexandre@rapaille.org>
---
Assisted by Claude to find the bugs and write these patches.

Changes in v2:
- Split the unreadable comparison into a helper with one memcmp() per
  struct and early returns (Bryan)
- Drop the vb2_get_num_buffers() check, which could race with
  VIDIOC_REMOVE_BUFS and VIDIOC_CREATE_BUFS (Sashiko)
  https://sashiko.dev/#/patchset/20261223-iris-gen1-seq-unchanged-v1-1-3daa31ff751e@rapaille.org?part=1
- New patches 1-3
- Link to v1: https://patch.msgid.link/20261223-iris-gen1-seq-unchanged-v1-1-3daa31ff751e@rapaille.org

---
Alexandre Rapaille (4):
      media: iris: return a LAST buffer for every decoder drain
      media: iris: requeue the DPBs when V4L2_DEC_CMD_START ends a drain
      media: iris: hold back input queued during a Gen1 decoder drain
      media: iris: don't restart Gen1 decoding when the sequence is unchanged

 .../platform/qcom/iris/iris_hfi_gen1_response.c    | 54 ++++++++++++++++++++++
 drivers/media/platform/qcom/iris/iris_instance.h   |  2 +
 drivers/media/platform/qcom/iris/iris_vb2.c        |  5 ++
 drivers/media/platform/qcom/iris/iris_vdec.c       | 37 ++++++++++++++-
 drivers/media/platform/qcom/iris/iris_vdec.h       |  1 +
 drivers/media/platform/qcom/iris/iris_vidc.c       |  3 ++
 6 files changed, 100 insertions(+), 2 deletions(-)
---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261223-iris-gen1-seq-unchanged-aec752c45362

Best regards,
--  
Alexandre Rapaille <alexandre@rapaille.org>

