From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Subject: [PATCH 0/2] media: qcom: iris: Fix DRC last-buffer error flag and
 spurious EOS
Date: Sun, 06 Dec 2026 19:55:26 +0100
Message-Id: <20261206-iris-drc-fixes-v1-0-3d273c4549a6@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAJ6vFWsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwMz3cyizGLdlKJk3bTMitRiXQtLk+RkE4O0JPMkAyWgpoKiVLAEUE9
 0LIRfXJqUlZpcAjJFqbYWAEESrvlyAAAA
X-Change-ID: 20261206-iris-drc-fixes-894cc40fb7b0
To: Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, Bryan O'Donoghue <bod@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796583332; l=1282;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=EZYV/uqwOXqj2kZHwZrwKEqoj5/q7vWniYzcvbu6U1Q=;
 b=e8+Y+2YSEK8uDeLhzD6VzaGTUwT1YL75l4GQBpUamoZ+P4oDSOAiVAY+i/yZB7ksRVnnIW9yh
 B5mwW5EqXwBD4dsiuZ5akM81FOof+ohHHt46dT4c9A54jZwc/QPBCLW
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two small fixes for Dynamic Resolution Change (DRC) handling in the
Qualcomm Iris VPU stateful decoder, tested on Qualcomm SM8750 (Iris VPU35):

1. Check the translated V4L2_BUF_FLAG_LAST flag rather than the raw
   HFI_BUF_FW_FLAG_LAST bit so zero-byte DRC drain buffers carrying
   HFI_BUF_FW_FLAG_PSC_LAST are not flagged with V4L2_BUF_FLAG_ERROR.
2. Skip queuing V4L2_EVENT_EOS while IRIS_INST_SUB_DRC_LAST is set, so
   userspace distinguishes DRC from End of Stream per the V4L2 stateful
   decoder specification.

Tooling note: patch formatting, upstream linux-next verification, and
changelog drafting were assisted by Antigravity (Gemini 4 Neon).

---
Lorenzo Golluscio (2):
      media: qcom: iris: Check V4L2_BUF_FLAG_LAST on empty capture buffers
      media: qcom: iris: Do not queue V4L2_EVENT_EOS during DRC drain

 drivers/media/platform/qcom/iris/iris_buffer.c            | 3 ++-
 drivers/media/platform/qcom/iris/iris_hfi_gen2_response.c | 2 +-
 drivers/media/platform/qcom/iris/iris_vb2.c               | 3 ++-
 3 files changed, 5 insertions(+), 3 deletions(-)
---
base-commit: 29beb21c21ada7207692b2d69fc58dcd15dab6e9
change-id: 20261206-iris-drc-fixes-894cc40fb7b0

Best regards,
--  
Lorenzo Golluscio <gollusciolorenzo@gmail.com>

