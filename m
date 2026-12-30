From: Alexandre Rapaille <alexandre@rapaille.org>
Subject: [PATCH v3 0/5] media: iris: fix Gen1 decoder drains and unneeded
 restarts
Date: Wed, 30 Dec 2026 12:24:21 +0100
Message-Id: <20261230-iris-gen1-seq-unchanged-v3-0-789b0ff1effa@rapaille.org>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAOXpNGsC/4WOSw7CMAxEr4KyxqhxKL8V90As3MQtRigtCa1Aq
 HcnKRuEhFjOaPz8nipyEI5qN3uqwINEaX0KZj5T9kS+YRCXssICVxrRgASJ0LDXEPkKvX+vHBD
 bdYl2WZoVqnTdBa7lPpEPx3eOfXVme8u4vKgoMlSBEiJXvW+vMHXpj86Dk8RbGx6T26Az6L/Go
 EGDcURG1/W61LwP1JFcLrxoQ6OyyYCfqOVvFEIBG7RUc7EtnXNfqHEcX13wA6Y/AQAA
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798629862; l=3919;
 i=alexandre@rapaille.org; s=20261217; h=from:subject:message-id;
 bh=2ZP6LClg3Hf3r3t4nmCHZ0cw+XarnsslSljVNlDUQrg=;
 b=PzN/8KoGbgItg92uVc9NXmw1rrTHK/zuMhG+K2j3pVGLtDLy98rwm+C8QnK0ZY3L8ZFyGcxQl
 AzXnKSBYqv2AJuNtVxEILtLzDzf9pGt0Exw1bJWeVb/D6y/pDwqd8G/
X-Developer-Key: i=alexandre@rapaille.org; a=ed25519;
 pk=SaLC/j5p+yNXMkrUy/JE8hQ/gRhbC7dbu+v3DWxafn8=
X-Endpoint-Received: by B4 Relay for alexandre@rapaille.org/20261217 with auth_id=1906
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two problems with the Gen1 decoder, found on the Arduino UNO Q.

Videos played back to back (STOP, START, next video) stall:
- the second drain never gets a LAST buffer (patch 1)
- the flush at the end of a drain takes the DPBs from the firmware and
  nobody gives them back (patch 2)
- input queued before START is decoded too early (patch 3)
- after a session error, STOP returns 0 but LAST never comes (patch 4)

A 1280x720 VP9 video crashes the firmware after 3 frames, because the
driver restarts capture when nothing changed (patch 5).

Tested on the UNO Q only, on next-20261221, with Gen1 and Gen2 firmware.
SM8250 and SC7280 use the same Gen1 code, I don't have these boards.

River Zhou reported that SM8250 firmware can end a drain without a capture
buffer [2]. Agatti does the same when the EOS address is 0, so patch 2
still flushes in that case. Could someone with an SM8250 test it?

Still broken, as before:
- resuming a drain by restarting the OUTPUT queue, or the capture queue
  for VP9
- after a drain in the middle of a GOP, pictures are damaged until the
  next keyframe

V4L2_DEC_CMD_START doesn't work after a drain that ended without a capture
buffer. It didn't before either, but the client now waits instead of
getting an error.

Patch 1 makes the same change as part of 05/11 of Neil's series [3], which
I had missed. Patch 4 is the same change as 13/26 of Dmitry's series [1].
The tests also pass on top of Dmitry's series, with a separate encoder fix
added.

[1] https://lore.kernel.org/r/20261218-iris-gen1-fixes-v2-0-5eaaf1d8b652@oss.qualcomm.com
[2] https://lore.kernel.org/r/179861919574.6276.15289203165597266442@163.com
[3] https://lore.kernel.org/r/20261125-topic-iris-decoder-drc-fixes-v1-0-58b9f6b3fe86@linaro.org

Signed-off-by: Alexandre Rapaille <alexandre@rapaille.org>
---
Assisted by Claude to find the bugs and write these patches.

Changes in v3:
- Patch 2: only flush when no client buffer ends the drain, instead of
  requeuing the DPBs after every flush
- Patch 3: wake up waiting clients on a session error, send held input
  before the capture buffers, serialise STOP and START with STREAMOFF
- Patch 4: new
- Patch 5 (was 4): only the Agatti commit in Fixes
- Link to v2: https://patch.msgid.link/20261224-iris-gen1-seq-unchanged-v2-0-82cafe095ddd@rapaille.org

Changes in v2:
- Split the unreadable comparison into a helper with one memcmp() per
  struct and early returns (Bryan)
- Drop the vb2_get_num_buffers() check, which could race with
  VIDIOC_REMOVE_BUFS and VIDIOC_CREATE_BUFS (Sashiko)
  https://sashiko.dev/#/patchset/20261223-iris-gen1-seq-unchanged-v1-1-3daa31ff751e@rapaille.org?part=1
- New patches 1-3
- Link to v1: https://patch.msgid.link/20261223-iris-gen1-seq-unchanged-v1-1-3daa31ff751e@rapaille.org

---
Alexandre Rapaille (5):
      media: iris: return a LAST buffer for every decoder drain
      media: iris: don't flush the Gen1 firmware after every drain
      media: iris: hold back input queued during a Gen1 decoder drain
      media: iris: refuse decoder and encoder commands after a session error
      media: iris: don't restart Gen1 decoding when the sequence is unchanged

 .../platform/qcom/iris/iris_hfi_gen1_response.c    | 97 ++++++++++++++++++----
 drivers/media/platform/qcom/iris/iris_instance.h   |  2 +
 drivers/media/platform/qcom/iris/iris_state.c      |  7 ++
 drivers/media/platform/qcom/iris/iris_vb2.c        |  8 +-
 drivers/media/platform/qcom/iris/iris_vdec.c       | 31 ++++++-
 drivers/media/platform/qcom/iris/iris_vdec.h       |  1 +
 drivers/media/platform/qcom/iris/iris_vidc.c       |  3 +
 7 files changed, 129 insertions(+), 20 deletions(-)
---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261223-iris-gen1-seq-unchanged-aec752c45362

Best regards,
--  
Alexandre Rapaille <alexandre@rapaille.org>

