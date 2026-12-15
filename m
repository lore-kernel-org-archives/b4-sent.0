From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Subject: [PATCH 0/2] media: qcom: camss: Fix runtime resume error handling
Date: Tue, 15 Dec 2026 14:12:11 +0100
Message-Id: <20261215-camss-runtime-resume-cleanup-v1-0-5a262995f188@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAKs8IWsC/yXMQQrCMBBG4auUWTuQpDagVxEXMf7qiI1lphGh9
 O5GXT2+zVvIoAKjfbeQ4iUmz9LgNx3lWypXsJybKbgQffAD5zSasdYyywhWWG3JD6RSJ0YMvXO
 77ZBiT20xKS7y/u0Px7+tnu7I8/dJ6/oBC0TqM4AAAAA=
X-Change-ID: 20261215-camss-runtime-resume-cleanup-e62300945a63
To: Bryan O'Donoghue <bryan.odonoghue@linaro.org>, 
 Vladimir Zapolskiy <vladimir.zapolskiy@linaro.org>, 
 Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797340331; l=1790;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=sMweH8j6/oRSlP7Wj99M4ayAovThcBrxz2JzZl3nzWw=;
 b=Y/H1nFPAfchUBJjuEylVuTnqPpUX0KoCjSnqAYrWk12ZyqWH4ejPQxVsFXjDIOcxhw8leRsO6
 1Yk1QcZt8GgDpfCG5fHtQoifH5c2uAjeO9m/uglVRAasr5CVElv/vsA
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fix two resource leaks when icc_set_bw() fails in camss_runtime_resume():
clear earlier interconnect bandwidth votes (patch 1) and suspend the PM
clocks enabled before the interconnect loop (patch 2).

These patches split out the error-handling fixes from the withdrawn
CAMSS clk_bulk conversion [1]. Both target media-next; backports to
kernels without the CPU latency QoS request need a minor context
adjustment in the error path.

Build-tested camss.o with LLVM=1 W=1 on arm64 (CONFIG_PM=y,
CONFIG_PM_CLK=y) and x86_64 COMPILE_TEST (CONFIG_PM=y with
CONFIG_PM_CLK=n, and CONFIG_PM=n), and verified the error path on a
OnePlus Pad 3 (SM8750, v7.4-rc7 with Loic's pm_clk series [2]) by
injecting -EIO in icc_set_bw() at i=1, i=0, and probe-time resume.
With the patches applied, all interconnect votes returned to 0/0 and
all three shared PM clocks returned to enable_cnt=0 and prepare_cnt=0
with no warnings.

[1] https://lore.kernel.org/r/20261213-camss-clk-bulk-pm-v1-1-97b87738f212@gmail.com
[2] https://lore.kernel.org/r/20261110-clk-leak-v2-0-d044cf0c3f1d@oss.qualcomm.com

AI assistance was used during the initial audit and patch prep; all
changes and hardware tests were reviewed and verified manually.

Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
---
Lorenzo Golluscio (2):
      media: qcom: camss: Roll back interconnect votes on resume failure
      media: qcom: camss: Suspend PM clocks on runtime resume failure

 drivers/media/platform/qcom/camss/camss.c | 18 ++++++++++++++----
 1 file changed, 14 insertions(+), 4 deletions(-)
---
base-commit: 18bc3012f24ca15c0650f707cbaf55e49d3d64f8
change-id: 20261215-camss-runtime-resume-cleanup-e62300945a63

Best regards,
--  
Lorenzo Golluscio <gollusciolorenzo@gmail.com>

