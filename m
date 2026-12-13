From: Maoyi Xie <maoyixie.tju@gmail.com>
Subject: [PATCH 0/3] media: venus: fix three out-of-bounds accesses
Date: Sun, 13 Dec 2026 14:45:32 +0800
Message-Id: <20261213-venus-bounds-v1-0-3e2c1921ffad@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAw/HmsC/1WMywrCMBBFf6XM2oFmoEX8FXGRpLc2LqaSMUUo/
 XcTXbk893F2MuQEo0u3U8aWLK1awZ06iovXOzhNlUl6GZ044Q1ajMNadDLGuccgMoyz81Qvz4w
 5vb+66+3HVsID8dUcbRG8gUP2GpcW/dlaR8fxAV/Z7JCUAAAA
X-Change-ID: 20261212-venus-bounds-e80e52256f1a
To: Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Bryan O'Donoghue <bod@kernel.org>
Cc: Maoyi Xie <maoyixie.tju@gmail.com>, 
 Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>, 
 Stanimir Varbanov <stanimir.k.varbanov@gmail.com>, 
 Praveen Kakkolangara <praveen.kakkolangara@aumovio.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, linux-arm-msm@vger.kernel.org, 
 linux-media@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797144332; l=1175;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=V4PhEH/ht63f0ag3rtCUIRFZIxcofaPvL4KCYwWstQU=;
 b=MP2jxlCHY34iZSR5D/rueLfQf1egdAuU/3TXFG/a3LKb2uWOcYQqzUztuHYfGtBh/KXz7o8VU
 fRLrYGBwaMMD0bRH0EyN6uXQcydKOyorwpFbOhF0qdymoasDBWmXbk+
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These patches fix three out-of-bounds accesses that data from the
firmware can cause. Patches 1 and 2 close gaps in checks the driver
already has. Patch 3 is hardening against a count that no firmware is
known to send. The patches are independent.

Found with a CodeQL-based static analysis tool that we are developing.
Each case was reproduced in a userspace harness under sanitizers. Not
tested on hardware. Compile-tested with W=1 on next-20261211.

I used an LLM to help write the harnesses and these patches.

---
Maoyi Xie (3):
      media: venus: hfi: cap the SFR message to the data area
      media: venus: hfi_parser: check counts against the remaining bytes
      media: venus: pm_helpers: bound the payload loop by the array size

 drivers/media/platform/qcom/venus/hfi_parser.c | 36 ++++++++++++++++++++------
 drivers/media/platform/qcom/venus/hfi_venus.c  |  4 +--
 drivers/media/platform/qcom/venus/pm_helpers.c |  3 ++-
 3 files changed, 32 insertions(+), 11 deletions(-)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261212-venus-bounds-e80e52256f1a

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

