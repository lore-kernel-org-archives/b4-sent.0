From: Alexandre Rapaille <arapaille@atlr-engineering.com>
Date: Thu, 03 Dec 2026 11:57:00 +0100
Subject: [PATCH v2 1/2] mailbox: Add mbox_request_channel_optional()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-smsm-null-mbox-v2-1-b4b6e224b127@atlr-engineering.com>
References: <20261203-smsm-null-mbox-v2-0-b4b6e224b127@atlr-engineering.com>
In-Reply-To: <20261203-smsm-null-mbox-v2-0-b4b6e224b127@atlr-engineering.com>
To: Jassi Brar <jassisinghbrar@gmail.com>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Luca Weiss <luca@lucaweiss.eu>
Cc: linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 Alexandre Rapaille <arapaille@atlr-engineering.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796295420; l=5111;
 i=arapaille@atlr-engineering.com; s=20261118; h=from:subject:message-id;
 bh=oamTsi2zh4l3JQM5AdRv/8Zs9HcQBaZywxSOTejJgu0=;
 b=EGus2I6FyXYRU0XzhqmLXfDG9oX/jabbNiRa48o0HybyHgGgYpYipZ78xI9zu9ivjUFfSEO1s
 fH1bCcyp9XyDcRrNa0pzVh1pacaG2ofQxAKg3C19bWSZ65Fy3o523nL
X-Developer-Key: i=arapaille@atlr-engineering.com; a=ed25519;
 pk=xskH/sIiNU/aZCeGeBB1TK/AuiG3MXlX0m2wMlbMl08=
X-Endpoint-Received: by B4 Relay for arapaille@atlr-engineering.com/20261118 with auth_id=1560
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some clients have mailboxes for only some of their 'mboxes' indexes and
fall back to another doorbell for the rest. mbox_request_channel() logs
an error for each missing or empty entry before the client can fall back.

Add an _optional variant that returns NULL for such an entry, like the
other *_get_optional() helpers.

Suggested-by: Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>
Signed-off-by: Alexandre Rapaille <arapaille@atlr-engineering.com>
---
 drivers/mailbox/mailbox.c      | 62 ++++++++++++++++++++++++++++++------------
 include/linux/mailbox_client.h |  1 +
 2 files changed, 45 insertions(+), 18 deletions(-)

diff --git a/drivers/mailbox/mailbox.c b/drivers/mailbox/mailbox.c
index efacd24a085d..2702367a34d0 100644
--- a/drivers/mailbox/mailbox.c
+++ b/drivers/mailbox/mailbox.c
@@ -408,24 +408,8 @@ int mbox_bind_client(struct mbox_chan *chan, struct mbox_client *cl)
 }
 EXPORT_SYMBOL_GPL(mbox_bind_client);
 
-/**
- * mbox_request_channel - Request a mailbox channel.
- * @cl: Identity of the client requesting the channel.
- * @index: Index of mailbox specifier in 'mboxes' property.
- *
- * The Client specifies its requirements and capabilities while asking for
- * a mailbox channel. It can't be called from atomic context.
- * The channel is exclusively allocated and can't be used by another
- * client before the owner calls mbox_free_channel.
- * After assignment, any packet received on this channel will be
- * handed over to the client via the 'rx_callback'.
- * The framework holds reference to the client, so the mbox_client
- * structure shouldn't be modified until the mbox_free_channel returns.
- *
- * Return: Pointer to the channel assigned to the client if successful.
- *		ERR_PTR for request failure.
- */
-struct mbox_chan *mbox_request_channel(struct mbox_client *cl, int index)
+static struct mbox_chan *__mbox_request_channel(struct mbox_client *cl, int index,
+						bool optional)
 {
 	struct fwnode_reference_args fwspec;
 	struct fwnode_handle *fwnode;
@@ -451,6 +435,8 @@ struct mbox_chan *mbox_request_channel(struct mbox_client *cl, int index)
 	ret = fwnode_property_get_reference_args(fwnode, "mboxes", "#mbox-cells",
 						 0, index, &fwspec);
 	if (ret) {
+		if (optional && ret == -ENOENT)
+			return NULL;
 		dev_err(dev, "%s: can't parse \"%s\" property\n", __func__, "mboxes");
 		return ERR_PTR(ret);
 	}
@@ -488,8 +474,48 @@ struct mbox_chan *mbox_request_channel(struct mbox_client *cl, int index)
 
 	return chan;
 }
+
+/**
+ * mbox_request_channel - Request a mailbox channel.
+ * @cl: Identity of the client requesting the channel.
+ * @index: Index of mailbox specifier in 'mboxes' property.
+ *
+ * The Client specifies its requirements and capabilities while asking for
+ * a mailbox channel. It can't be called from atomic context.
+ * The channel is exclusively allocated and can't be used by another
+ * client before the owner calls mbox_free_channel.
+ * After assignment, any packet received on this channel will be
+ * handed over to the client via the 'rx_callback'.
+ * The framework holds reference to the client, so the mbox_client
+ * structure shouldn't be modified until the mbox_free_channel returns.
+ *
+ * Return: Pointer to the channel assigned to the client if successful.
+ *		ERR_PTR for request failure.
+ */
+struct mbox_chan *mbox_request_channel(struct mbox_client *cl, int index)
+{
+	return __mbox_request_channel(cl, index, false);
+}
 EXPORT_SYMBOL_GPL(mbox_request_channel);
 
+/**
+ * mbox_request_channel_optional - Request a mailbox channel that may be absent.
+ * @cl: Identity of the client requesting the channel.
+ * @index: Index of mailbox specifier in 'mboxes' property.
+ *
+ * Like mbox_request_channel(), but a missing or empty 'mboxes' entry at
+ * @index is not an error.
+ *
+ * Return: Pointer to the channel assigned to the client if successful,
+ *		NULL if there is no entry at @index,
+ *		ERR_PTR for request failure.
+ */
+struct mbox_chan *mbox_request_channel_optional(struct mbox_client *cl, int index)
+{
+	return __mbox_request_channel(cl, index, true);
+}
+EXPORT_SYMBOL_GPL(mbox_request_channel_optional);
+
 struct mbox_chan *mbox_request_channel_byname(struct mbox_client *cl,
 					      const char *name)
 {
diff --git a/include/linux/mailbox_client.h b/include/linux/mailbox_client.h
index e5997120f45c..042bc0e19158 100644
--- a/include/linux/mailbox_client.h
+++ b/include/linux/mailbox_client.h
@@ -41,6 +41,7 @@ int mbox_bind_client(struct mbox_chan *chan, struct mbox_client *cl);
 struct mbox_chan *mbox_request_channel_byname(struct mbox_client *cl,
 					      const char *name);
 struct mbox_chan *mbox_request_channel(struct mbox_client *cl, int index);
+struct mbox_chan *mbox_request_channel_optional(struct mbox_client *cl, int index);
 int mbox_send_message(struct mbox_chan *chan, void *mssg);
 int mbox_flush(struct mbox_chan *chan, unsigned long timeout);
 void mbox_client_txdone(struct mbox_chan *chan, int r); /* atomic */

-- 
2.43.0

