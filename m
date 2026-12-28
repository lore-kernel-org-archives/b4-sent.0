From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Mon, 28 Dec 2026 09:46:59 -0600
Subject: [PATCH net 4/4] net: ipa: Send the plain size of the statistics
 regions to the modem
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-ipa-four-fixes-v1-4-644f89377e7d@gmail.com>
References: <20261228-ipa-four-fixes-v1-0-644f89377e7d@gmail.com>
In-Reply-To: <20261228-ipa-four-fixes-v1-0-644f89377e7d@gmail.com>
To: Alex Elder <elder@kernel.org>, Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: netdev@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798472816; l=1589;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=GB0k2U/NIpMM03TKkkvbFgm7E5RULXyVa7fIWnw9aW4=;
 b=mGNUgGSGsLvKdTxiK/gk/6vFsyUcjdgxJ9MwxL0Q+DUB0zxx+gunGK1AjOqQQf4yU/5EOmb52
 HUKRaJa/M1sCtMmB3daRD15yggkZ0yEgoUeYF0pMlBaGWeHx0IG4FhI
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The INIT_DRIVER request tells the modem where the quota and drop
statistics are in IPA-local memory, as an offset and a size each. The
offset of the shared memory within IPA-local memory belongs in the first
only, but it is added to the size as well, so the modem is given a
region that is too large by that offset. Nothing changes where that
offset is zero.

The vendor driver sends the plain size.

This changes the message for IPA v4.0 and later. It was found by reading
the code; no failure is known to come from it.

Fixes: 530f9216a953 ("soc: qcom: ipa: AP/modem communications")
Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
 drivers/net/ipa/ipa_qmi.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/net/ipa/ipa_qmi.c b/drivers/net/ipa/ipa_qmi.c
index d771f3a71..bf358771a 100644
--- a/drivers/net/ipa/ipa_qmi.c
+++ b/drivers/net/ipa/ipa_qmi.c
@@ -380,7 +380,7 @@ init_modem_driver_req(struct ipa_qmi *ipa_qmi)
 			req.hw_stats_quota_base_addr =
 				ipa->mem_offset + mem->offset;
 			req.hw_stats_quota_size_valid = 1;
-			req.hw_stats_quota_size = ipa->mem_offset + mem->size;
+			req.hw_stats_quota_size = mem->size;
 		}
 
 		/* If the DROP stats region is defined, include it */
@@ -390,7 +390,7 @@ init_modem_driver_req(struct ipa_qmi *ipa_qmi)
 			req.hw_stats_drop_base_addr =
 				ipa->mem_offset + mem->offset;
 			req.hw_stats_drop_size_valid = 1;
-			req.hw_stats_drop_size = ipa->mem_offset + mem->size;
+			req.hw_stats_drop_size = mem->size;
 		}
 	}
 

-- 
2.43.0

