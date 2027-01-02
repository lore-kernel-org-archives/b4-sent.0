From: Edward Jessen <edwardjessen@gmail.com>
Subject: [PATCH v2 0/3] media: venus: CP IOVA and HFI 1xx/3xx encoder
 buffer fixes
Date: Fri, 01 Jan 2027 21:19:54 -0600
Message-Id: <20270101-venus-hfi3xx-v2-0-1e6b1c03d339@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNQQ6CMBBFr0JmbU2nxmBdeQ/DopYBxkhrWmhqC
 He34NrlS95/f4FIgSnCtVogUOLI3hVQhwrsYFxPgtvCoKSqJUoUidwcxdDxKWeha2uMQVRoaii
 Td6CO8567Nz+O8+NJdtoamzFwnHz47H8JN+9POqGQQrd41hLVRaG+9aPh19H6EZp1Xb9h01qru
 gAAAA==
X-Change-ID: 20270101-venus-hfi3xx-97caaa1121a7
To: Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Bryan O'Donoghue <bod@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Vishnu Reddy <busanna.reddy@oss.qualcomm.com>, 
 Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>, 
 Stanimir Varbanov <stanimir.varbanov@linaro.org>, 
 Hans Verkuil <hverkuil@kernel.org>, Tomasz Figa <tfiga@chromium.org>, 
 Alexandre Courbot <acourbot@chromium.org>
Cc: linux-media@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Mauro Carvalho Chehab <mchehab+samsung@kernel.org>, 
 Edward Jessen <edwardjessen@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798859994; l=2641;
 i=edwardjessen@gmail.com; h=from:subject:message-id;
 bh=ZDzKnA31aC0F0IhHJwTPoBakqfIlAxuIQj2asmEgutE=;
 b=GvyXZuQ2tgG/+Eqg5SyiCW1j7Vsgkuf/aoM3N6W55SX5oyrl/0iafyphsUuLDCBaYmKMzuBRT
 92jSLMFXKu8DhaxHpC02d5jJsQ2pgS9oWuzLAHuBgxVdk9JgvjD/L4s
X-Developer-Key: i=edwardjessen@gmail.com; a=ed25519;
 pk=i/CaLjB/3M5LmIrYjEEcl4NadtmQXb5CS2fgn8A5PkQ=
X-Endpoint-Received: by B4 Relay for edwardjessen@gmail.com/default with auth_id=2081
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series fixes CP IOVA reservation and HFI 1xx/3xx encoder buffer
handling uncovered during Venus 4.4 bring-up on SDM630 (Motorola Moto X4,
sdm630-motorola-payton).

Tested on Motorola Moto X4 (XT1900-1, SDM630 / Venus 4.4 /
VIDEO.VE.4.4-00060): verified REQBUFS restricts capture to VB2_MMAP with
dynamic HFI_BUFFER_OUTPUT sizing (4 buffers), VIDIOC_CREATE_BUFS returns
-ENOTTY, and GStreamer v4l2h264enc encodes 720p30 H.264 cleanly with
zero dmesg errors.

Tool-Generated Content Disclosure: Patches and commit messages were
reworked with assistance from Google Antigravity addressing Sashiko AI
review feedback on v1; reviewed, hardware-tested, and signed off by
Edward Jessen.

Signed-off-by: Edward Jessen <edwardjessen@gmail.com>
---
Changes in v2:
- Patch 1 (core): Dropped the IS_V3() guard so HFI 4xx platforms with
  cp_size > VENUS_NP_RESERVE_IOVA_SIZE are also covered, and added the
  Fixes tag (953439251b59).
- Patch 2 (venc): Split out the m2m double-submit fix, set
  inst->enc_state = VENUS_ENC_STATE_ENCODING before submitting initial
  buffers, signal venus_helper_vb2_queue_error() and return 0 on initial
  submit failure so stop_streaming() tears down HFI cleanly, removed the
  now-unused venus_helper_m2m_device_run() helper, and added the Fixes
  tag (aaaa93eda64b).
- Patch 3 (venc): Split out static capture mode on HFI 1xx/3xx,
  restricted dst_vq->io_modes to VB2_MMAP on IS_V1() || IS_V3(), disabled
  VIDIOC_CREATE_BUFS cleanly via v4l2_disable_ioctl() in venc_probe()
  (verified with GStreamer v4l2bufferpool), queried HFI_BUFFER_OUTPUT
  dynamically via venc_cap_num_buffers(), and added the Fixes tag
  (f03835204f70).
- Dropped v1 Patch 3/3 (untagged EOS FBD) to redesign separately after
  Sashiko review identified locking, DPB, and startup-state issues.
- Link to v1: https://patch.msgid.link/20270101-venus-hfi3xx-v1-0-9d1590128219@gmail.com

---
Edward Jessen (3):
      media: venus: core: reserve full CP IOVA region
      media: venus: venc: avoid double-submitting buffers in m2m device_run
      media: venus: venc: use static capture buffer mode on HFI 1xx/3xx

 drivers/media/platform/qcom/venus/core.c    |  3 +-
 drivers/media/platform/qcom/venus/helpers.c | 34 ++++++---------------
 drivers/media/platform/qcom/venus/helpers.h |  1 -
 drivers/media/platform/qcom/venus/venc.c    | 46 +++++++++++++++++++++++++++--
 4 files changed, 55 insertions(+), 29 deletions(-)
---
base-commit: 87b69755cfd30f028f8f8822a7f1ea88036f7d88
change-id: 20270101-venus-hfi3xx-97caaa1121a7

Best regards,
--  
Edward Jessen <edwardjessen@gmail.com>

