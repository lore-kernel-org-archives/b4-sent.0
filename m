From: Edward Jessen <edwardjessen@gmail.com>
Subject: [PATCH 0/3] media: venus: HFI 3xx CP IOVA, encoder buffer, and EOS
 fixes
Date: Fri, 01 Jan 2027 13:25:47 -0600
Message-Id: <20270101-venus-hfi3xx-v1-0-9d1590128219@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMMQ6DMAxA0asgz0SK0yEqV0EdTDDFDAHFBUWKc
 nfSdnzD/wWUk7DC0BVIfInKHhuw7yCsFN9sZG4GZ523aNFcHE816yKPnM3TByJCdEgeWnIkXiT
 /duPrbz2njcPn+4Bab5mHvhlwAAAA
X-Change-ID: 20270101-venus-hfi3xx-97caaa1121a7
To: Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Bryan O'Donoghue <bod@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Edward Jessen <edwardjessen@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798831547; l=2349;
 i=edwardjessen@gmail.com; h=from:subject:message-id;
 bh=V2BrQ33e0fO68EoIyHN3a9s4TSed/n43FkSDCiuav+k=;
 b=o/aqDL7ezRDSgWD8WHqYfqNpar1l5kR/u5OCjnweoPHi/f9BdLgNj8APC4x+5zwHp9VA+1BMc
 a8euPdURLZvCv2IUQKLoyXsO/IQTuh91QGYYn1oivaEP+K3hELu3B7q
X-Developer-Key: i=edwardjessen@gmail.com; a=ed25519;
 pk=i/CaLjB/3M5LmIrYjEEcl4NadtmQXb5CS2fgn8A5PkQ=
X-Endpoint-Received: by B4 Relay for edwardjessen@gmail.com/default with auth_id=2081
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series fixes three HFI 3xx (Venus 4.4 / VIDEO.VE.4.4-00060) bugs
uncovered during bring-up on SDM630 (Motorola Moto X4,
sdm630-motorola-payton):

1. Reserve max(core->res->cp_size, VENUS_NP_RESERVE_IOVA_SIZE) on
   IS_V3() so non-pixel buffers stay outside the protected IOVA range.
2. Operate HFI 1xx/3xx encoder sessions in static capture buffer mode
   and use a no-op venc_m2m_device_run() (matching vdec.c) to avoid
   double-submitting buffers and asserting VBUF_ReleaseByPtrEx.
3. Handle untagged EOS FBD packets (packet_buffer = 0, output_tag = -1)
   in vdec_buf_done() and venc_buf_done() and queue V4L2_EVENT_EOS.

Note: These exclude HFI 3xx fixes already circulating separately (e.g.,
H.264 8x8 transform on V3, V3 stop cmd device_addr = 0, and vdec real
EOS buffer allocation).

Verification:
- Previously hardware-tested together on Motorola Moto X4 (XT1900-1,
  Venus 4.4 / VIDEO.VE.4.4-00060).
- Each split patch compiles cleanly with zero warnings (arm64) and
  passes scripts/checkpatch.pl --strict with 0 errors, 0 warnings,
  0 checks.
- Non-SDM630 Venus generations (HFI 1xx/4xx/6xx) were not
  hardware-tested.

Tool-Generated Content Disclosure:
- Tools used: Google Antigravity (patch splitting, commit messages, and
  cover letter drafting), arm64 kernel build, and scripts/checkpatch.pl
  --strict.
- Scope: Patches, commit messages, and cover letter drafted with AI
  assistance and reviewed, hardware-tested, and signed off by Edward
  Jessen.
- Not tested: Non-SDM630 Venus generations (HFI 1xx/4xx/6xx).

Signed-off-by: Edward Jessen <edwardjessen@gmail.com>
---
Edward Jessen (3):
      media: venus: core: reserve full CP IOVA region on HFI 3xx
      media: venus: venc: use static capture buffers and fix m2m double-submit
      media: venus: handle untagged EOS FBD and queue V4L2_EVENT_EOS

 drivers/media/platform/qcom/venus/core.c    |  3 ++
 drivers/media/platform/qcom/venus/helpers.c |  9 +++++
 drivers/media/platform/qcom/venus/vdec.c    | 18 +++++++++-
 drivers/media/platform/qcom/venus/venc.c    | 55 +++++++++++++++++++++++++----
 4 files changed, 78 insertions(+), 7 deletions(-)
---
base-commit: 87b69755cfd30f028f8f8822a7f1ea88036f7d88
change-id: 20270101-venus-hfi3xx-97caaa1121a7

Best regards,
--  
Edward Jessen <edwardjessen@gmail.com>

