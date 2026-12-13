From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Subject: [PATCH 0/2] soc: qcom: apr: Fix GPR probe callback race and
 teardown UAF
Date: Sun, 13 Dec 2026 14:22:08 +0100
Message-Id: <20261213-apr-gpr-callback-races-v1-0-64cd546c3a65@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAACcHmsC/yXMQQ6CQAyF4auQrm3CzKBBr2JYdErBKkHSqjEh3
 N1RF2/xLd6/goupOJyqFUxe6nqfC8KuAr7QPApqXwyxjocQQ0JaDMcypmnKxDc0YnFs4pCPtez
 bNiUo58Vk0PcvfO7+9me+Cj++Ndi2DzywGSF6AAAA
X-Change-ID: 20261213-apr-gpr-callback-races-42fb90e58833
To: Srinivas Kandagatla <srini@kernel.org>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>, 
 Mohit Sharma <mohit.sharma@oss.qualcomm.com>, 
 Shawn Guo <shengchao.guo@oss.qualcomm.com>, linux-sound@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>, stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797168129; l=1684;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=cel4ZkDiGt2zna6re30ogydRp6vvnFl8cxM9zvcRUO4=;
 b=ZG4JKiSkD7So3iXjNy3cQ8E6jklEm7psFbRBO93IW/eHJ+yZdgaMwK4y5fg43WCgsJcrFw2/b
 aohKHTU/3kGDyJYKwuYzyicVdzSwoGd0U+uSJp5JKDWHhh29W+Fbup0
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This two-patch series fixes two RX callback lifetime bugs in the Qualcomm
APR/GPR bus driver:

1. Install adev->svc.callback under apr->svcs_lock before invoking
   adrv->probe(), and snapshot svc->callback and svc->priv under
   gpr->svcs_lock in gpr_do_rx_callback(). On probe failure, clear the
   callback and flush apr->rxwq before devres unwinds driver state.

   This resolves the probe-time q6apm command timeout previously discussed
   in Mohit Sharma's series [1], without the extra router-type branching
   questioned during review, while closing the concurrent svcs_lock data
   race and probe-failure use-after-free.

2. Flush apr->rxwq after removing the service from apr->svcs_idr in
   apr_device_remove(), matching gpr_free_port() and the apr_add_device()
   error path so an in-flight RX callback cannot outlive device removal.

Tooling note: AI assistance was used during audit and patch drafting; all
changes and build checks were reviewed and verified by me, with the
underlying probe-race fix runtime-tested on a OnePlus Pad 3 (SM8750).

[1] https://lore.kernel.org/r/20261022144130.2443667-3-mohit.sharma@oss.qualcomm.com

Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
---
Lorenzo Golluscio (2):
      soc: qcom: apr: Install GPR callback before client probe
      soc: qcom: apr: Flush RX workqueue on device removal

 drivers/soc/qcom/apr.c | 27 +++++++++++++++++++++------
 1 file changed, 21 insertions(+), 6 deletions(-)
---
base-commit: 29beb21c21ada7207692b2d69fc58dcd15dab6e9
change-id: 20261213-apr-gpr-callback-races-42fb90e58833

Best regards,
--  
Lorenzo Golluscio <gollusciolorenzo@gmail.com>

