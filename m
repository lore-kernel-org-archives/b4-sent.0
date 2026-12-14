From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Mon, 14 Dec 2026 14:44:23 +0800
Subject: [PATCH iwlwifi-next 2/4] wifi: iwlwifi: dvm: bound the NoA copy by
 the notification length
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-iwlwifi-dvm-fw-checks-v1-2-b84e12bb9750@gmail.com>
References: <20261214-iwlwifi-dvm-fw-checks-v1-0-b84e12bb9750@gmail.com>
In-Reply-To: <20261214-iwlwifi-dvm-fw-checks-v1-0-b84e12bb9750@gmail.com>
To: Miri Korenblit <miriam.rachel.korenblit@intel.com>
Cc: Maoyi Xie <maoyixie.tju@gmail.com>, linux-wireless@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797230661; l=1386;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=HYsfaORiwlqKgp0uW3bUNjj6yUy4Du3ARkWkQ+aKkXs=;
 b=S0IERD3psSSPVdc4r5CCrR/JKE8cQJT7eZEbsfN3qHCnqzsl1GQAL/AcMxFFk0KuuxrDrHMeD
 0q6zqDreue7AJhFmqO6LKZGrIlKIokJrrfVOo/2UnSZDR9HZJxvKDMS
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

iwlagn_rx_noa_notification() copies noa_attribute.length + 3 bytes from
the notification into the NoA data for probe responses. The length
comes from the firmware and is not checked against the payload. A
larger value reads up to 64 KiB past the payload, beyond the receive
buffer.

Ignore such a notification.

Found with a CodeQL-based static analysis tool.
Reproduced in a userspace harness under AddressSanitizer. Not tested
on hardware.

Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/net/wireless/intel/iwlwifi/dvm/rx.c | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/drivers/net/wireless/intel/iwlwifi/dvm/rx.c b/drivers/net/wireless/intel/iwlwifi/dvm/rx.c
index 1ba3ca606713..bc11aec2d328 100644
--- a/drivers/net/wireless/intel/iwlwifi/dvm/rx.c
+++ b/drivers/net/wireless/intel/iwlwifi/dvm/rx.c
@@ -914,6 +914,13 @@ static void iwlagn_rx_noa_notification(struct iwl_priv *priv,
 		len += 1 + 2;
 		copylen += 1 + 2;
 
+		if (offsetof(struct iwl_wipan_noa_notification, noa_attribute) +
+		    copylen > iwl_rx_packet_payload_len(pkt)) {
+			IWL_ERR(priv, "NoA attribute of %u bytes too long\n",
+				copylen);
+			return;
+		}
+
 		new_data = kmalloc_flex(*new_data, data, len, GFP_ATOMIC);
 		if (new_data) {
 			new_data->length = len;

-- 
2.34.1

