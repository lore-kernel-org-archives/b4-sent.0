From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Wed, 30 Dec 2026 12:37:51 -0600
Subject: [PATCH net v2 2/4] net: ipa: Clean up the right channels when
 gsi_channel_init() fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-ipa-four-fixes-v2-2-b62d77b7ea6a@gmail.com>
References: <20261230-ipa-four-fixes-v2-0-b62d77b7ea6a@gmail.com>
In-Reply-To: <20261230-ipa-four-fixes-v2-0-b62d77b7ea6a@gmail.com>
To: Alex Elder <elder@kernel.org>, Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Manivannan Sadhasivam <mani@kernel.org>, Philipp Weber <kernel@phwe.de>, 
 Amit Bashan <bsnmyt594@gmail.com>, netdev@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798655869; l=1774;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=lLhGpXNMf8Wnq3YNjYV3cARFYq/rSgXuSB+ytDnW8bc=;
 b=hP7cqETcvcCvMCnJJ8+1hlwfwCYS4nanAYreKBX7BzP+TdrltL0VqoZhElGw9xZzxK5dv7ADr
 eFDXel7SDlVBt8hWFKkPIUDmun0wTMW2sWMjNU83DTaRS+k1D2/YIaa
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the initialization of a channel fails, gsi_channel_init() walks
back over the entries of the endpoint data array to clean up those
before it. It indexes the array to look at an entry, but takes the
channel ID from data->channel_id, which is that of the first entry, the
AP command endpoint. So the command channel is cleaned up once for each
earlier entry, which frees its memory more than once, and the other
channels are never cleaned up.

Use the channel ID of the entry. Entries of the modem must then be
skipped for every version, not only when the AP allocates the channels
for the modem: the modem numbers its channels separately, so its channel
ID can be that of an AP channel, and nothing was set up for it here.

Found by reading the code.

Fixes: 650d1603825d ("soc: qcom: ipa: the generic software interface")
Cc: stable@vger.kernel.org
Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
 drivers/net/ipa/gsi.c | 8 +++++---
 1 file changed, 5 insertions(+), 3 deletions(-)

diff --git a/drivers/net/ipa/gsi.c b/drivers/net/ipa/gsi.c
index 624649484..59388047a 100644
--- a/drivers/net/ipa/gsi.c
+++ b/drivers/net/ipa/gsi.c
@@ -2332,11 +2332,13 @@ static int gsi_channel_init(struct gsi *gsi, u32 count,
 	while (i--) {
 		if (ipa_gsi_endpoint_data_empty(&data[i]))
 			continue;
-		if (modem_alloc && data[i].ee_id == GSI_EE_MODEM) {
-			gsi->modem_channel_bitmap &= ~BIT(data[i].channel_id);
+		if (data[i].ee_id == GSI_EE_MODEM) {
+			if (modem_alloc)
+				gsi->modem_channel_bitmap &=
+						~BIT(data[i].channel_id);
 			continue;
 		}
-		gsi_channel_exit_one(&gsi->channel[data->channel_id]);
+		gsi_channel_exit_one(&gsi->channel[data[i].channel_id]);
 	}
 
 	return ret;

-- 
2.43.0

