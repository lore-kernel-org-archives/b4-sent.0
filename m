From: =?utf-8?q?Dawid_Wr=C3=B3bel?= <me@dawidwrobel.com>
Date: Fri, 11 Dec 2026 02:51:14 +0100
Subject: [PATCH RFC 3/7] bus: mhi: sahara: support the 32-bit memory debug
 commands
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261211-work-sdx55m-rfc-b4-v1-3-760486466777@dawidwrobel.com>
References: <20261211-work-sdx55m-rfc-b4-v1-0-760486466777@dawidwrobel.com>
In-Reply-To: <20261211-work-sdx55m-rfc-b4-v1-0-760486466777@dawidwrobel.com>
To: Manivannan Sadhasivam <mani@kernel.org>, 
 Jeff Hugo <jeff.hugo@oss.qualcomm.com>, Bjorn Helgaas <bhelgaas@google.com>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Abel Vesa <abelvesa@kernel.org>, 
 =?utf-8?q?Dawid_Wr=C3=B3bel?= <me@dawidwrobel.com>
Cc: Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Krishna Chaitanya Chundru <krishna.chundru@oss.qualcomm.com>, 
 Kishore Batta <kishore.batta@oss.qualcomm.com>, 
 Lorenzo Pieralisi <lpieralisi@kernel.org>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, Johan Hovold <johan@kernel.org>, 
 Chris Lew <christopher.lew@oss.qualcomm.com>, 
 Daniel J Blueman <daniel@quora.org>, 
 Sergey Ryazanov <ryazanov.s.a@gmail.com>, 
 Johannes Berg <johannes@sipsolutions.net>, mhi@lists.linux.dev, 
 linux-arm-msm@vger.kernel.org, linux-pci@vger.kernel.org, 
 linux-pm@vger.kernel.org, devicetree@vger.kernel.org, 
 netdev@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=15733; i=me@dawidwrobel.com;
 h=from:subject:message-id; bh=9lCbyvw3am1lv2wlZsYbL9+bzEHIb/VMepH7DHnN13M=;
 b=kA0DAAoWynV8R6nV7u0ByyZiAGsbVxahb1h9DYsC73Y4fJJGvu0yuZj1RNeiCkoxOiwra8uSK
 oh1BAAWCgAdFiEELmZSvDpT6ffu6PtXynV8R6nV7u0FAmsbVxYACgkQynV8R6nV7u2pGwD9HHT6
 CQoHzUI6Z0MYZydQHlV/n5yB0I6v1uGwsunq54YBAJFcDJNImT2z0NSZEG7RLg+g48/+R21ttkf
 FJOh7qvcP
X-Developer-Key: i=me@dawidwrobel.com; a=openpgp;
 fpr=B64A778E0E64049A70C831C8B7B81FA12B282A92
X-Endpoint-Received: by B4 Relay for me@dawidwrobel.com/default with auth_id=901
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Devices implementing Sahara protocol version 2.0, such as the SDX55M
modem, use the 32-bit memory debug commands (0x9/0xa), which the driver
does not handle: such a device just logs "Unknown command 9" and its
ramdump is lost.

- Parse the 32-bit debug packet and dump table.
- Pick the request width in one helper used by all three memory read
  sites.
- Hand the dump to userspace in the existing 64-bit-wide format, so
  the sysfs interface stays unchanged.
- Share the dump table request between both widths, and reset the
  device in both when the request cannot be queued, instead of leaving
  it waiting.

Signed-off-by: Dawid Wróbel <me@dawidwrobel.com>
---
 drivers/bus/mhi/host/clients/sahara/sahara.c | 250 ++++++++++++++++++++-------
 1 file changed, 185 insertions(+), 65 deletions(-)

diff --git a/drivers/bus/mhi/host/clients/sahara/sahara.c b/drivers/bus/mhi/host/clients/sahara/sahara.c
index 30c9434756b6..5f0ed9647aa6 100644
--- a/drivers/bus/mhi/host/clients/sahara/sahara.c
+++ b/drivers/bus/mhi/host/clients/sahara/sahara.c
@@ -60,6 +60,8 @@
 #define SAHARA_END_OF_IMAGE_LENGTH	0x10
 #define SAHARA_DONE_LENGTH		0x8
 #define SAHARA_RESET_LENGTH		0x8
+#define SAHARA_MEM_DEBUG_LENGTH		0x10
+#define SAHARA_MEM_READ_LENGTH		0x10
 #define SAHARA_MEM_DEBUG64_LENGTH	0x18
 #define SAHARA_MEM_READ64_LENGTH	0x18
 #define SAHARA_COMMAND_READY_LENGTH	0x8
@@ -98,6 +100,14 @@ struct sahara_packet {
 			__le32 image;
 			__le32 status;
 		} end_of_image;
+		struct {
+			__le32 table_address;
+			__le32 table_length;
+		} memory_debug;
+		struct {
+			__le32 memory_address;
+			__le32 memory_length;
+		} memory_read;
 		struct {
 			__le64 table_address;
 			__le64 table_length;
@@ -122,6 +132,14 @@ struct sahara_packet {
 	};
 };
 
+struct sahara_debug_table_entry {
+	__le32	type;
+	__le32	address;
+	__le32	length;
+	char	description[SAHARA_TABLE_ENTRY_STR_LEN];
+	char	filename[SAHARA_TABLE_ENTRY_STR_LEN];
+};
+
 struct sahara_debug_table_entry64 {
 	__le64	type;
 	__le64	address;
@@ -204,6 +222,8 @@ struct sahara_context {
 	u32				read_data_offset;
 	u32				read_data_length;
 	bool				is_mem_dump_mode;
+	/* Width selected by the memory debug command the device sent */
+	bool				mem_dump_32bit;
 	bool				non_streaming;
 	const char			*fw_folder;
 	bool				is_cmd_mode;
@@ -775,28 +795,57 @@ static void sahara_end_of_image(struct sahara_context *context)
 		dev_dbg(&context->mhi_dev->dev, "Unable to send done response %d\n", ret);
 }
 
-static void sahara_memory_debug64(struct sahara_context *context)
+/*
+ * Ask the device for a chunk of its memory, in whichever of the two memory
+ * debug dialects it speaks.
+ */
+static int sahara_queue_memory_read(struct sahara_context *context, u64 address, u64 length)
 {
-	int ret;
+	u32 pkt_len;
 
-	dev_dbg(&context->mhi_dev->dev,
-		"MEMORY DEBUG64 cmd received. length:%d table_address:%#llx table_length:%#llx\n",
-		le32_to_cpu(context->rx->length),
-		le64_to_cpu(context->rx->memory_debug64.table_address),
-		le64_to_cpu(context->rx->memory_debug64.table_length));
-
-	if (le32_to_cpu(context->rx->length) != SAHARA_MEM_DEBUG64_LENGTH) {
-		dev_err(&context->mhi_dev->dev, "Malformed memory debug64 packet - length %d\n",
-			le32_to_cpu(context->rx->length));
-		return;
+	if (context->mem_dump_32bit) {
+		if (range_end_overflows_t(u64, address, length, BIT_ULL(32))) {
+			dev_err(&context->mhi_dev->dev,
+				"Dump region %#llx+%#llx is out of range for 32-bit memory read\n",
+				address, length);
+			return -EINVAL;
+		}
+		pkt_len = SAHARA_MEM_READ_LENGTH;
+		context->tx[0]->cmd = cpu_to_le32(SAHARA_MEM_READ_CMD);
+		context->tx[0]->length = cpu_to_le32(pkt_len);
+		context->tx[0]->memory_read.memory_address = cpu_to_le32(address);
+		context->tx[0]->memory_read.memory_length = cpu_to_le32(length);
+	} else {
+		pkt_len = SAHARA_MEM_READ64_LENGTH;
+		context->tx[0]->cmd = cpu_to_le32(SAHARA_MEM_READ64_CMD);
+		context->tx[0]->length = cpu_to_le32(pkt_len);
+		context->tx[0]->memory_read64.memory_address = cpu_to_le64(address);
+		context->tx[0]->memory_read64.memory_length = cpu_to_le64(length);
 	}
 
-	context->dump_table_address = le64_to_cpu(context->rx->memory_debug64.table_address);
-	context->dump_table_length = le64_to_cpu(context->rx->memory_debug64.table_length);
+	return mhi_queue_buf(context->mhi_dev, DMA_TO_DEVICE, context->tx[0],
+			     pkt_len, MHI_EOT);
+}
+
+static size_t sahara_table_entry_size(bool is_32bit)
+{
+	return is_32bit ? sizeof(struct sahara_debug_table_entry) :
+			  sizeof(struct sahara_debug_table_entry64);
+}
 
-	if (context->dump_table_length % sizeof(struct sahara_debug_table_entry64) != 0 ||
+/*
+ * A device announces its crash dump with either memory debug command,
+ * independently of the protocol version it negotiated, and the command picks
+ * the width of every request and table entry that follows.
+ */
+static void sahara_read_dump_table(struct sahara_context *context, bool is_32bit)
+{
+	size_t entry_size = sahara_table_entry_size(is_32bit);
+	int ret;
+
+	if (context->dump_table_length % entry_size != 0 ||
 	    !context->dump_table_length) {
-		dev_err(&context->mhi_dev->dev, "Malformed memory debug64 packet - table length %lld\n",
+		dev_err(&context->mhi_dev->dev, "Malformed memory debug packet - table length %lld\n",
 			context->dump_table_length);
 		return;
 	}
@@ -810,6 +859,7 @@ static void sahara_memory_debug64(struct sahara_context *context)
 	 */
 
 	context->is_mem_dump_mode = true;
+	context->mem_dump_32bit = is_32bit;
 
 	/*
 	 * Assume that the table is smaller than our MTU so that we can read it
@@ -823,17 +873,60 @@ static void sahara_memory_debug64(struct sahara_context *context)
 		return;
 	}
 
-	context->tx[0]->cmd = cpu_to_le32(SAHARA_MEM_READ64_CMD);
-	context->tx[0]->length = cpu_to_le32(SAHARA_MEM_READ64_LENGTH);
-	context->tx[0]->memory_read64.memory_address = cpu_to_le64(context->dump_table_address);
-	context->tx[0]->memory_read64.memory_length = cpu_to_le64(context->dump_table_length);
-
 	context->rx_size_requested = context->dump_table_length;
 
-	ret = mhi_queue_buf(context->mhi_dev, DMA_TO_DEVICE, context->tx[0],
-			    SAHARA_MEM_READ64_LENGTH, MHI_EOT);
-	if (ret)
+	ret = sahara_queue_memory_read(context, context->dump_table_address,
+				       context->dump_table_length);
+	if (ret) {
 		dev_err(&context->mhi_dev->dev, "Unable to send read for dump table %d\n", ret);
+		sahara_send_reset(context);
+	}
+}
+
+static void sahara_memory_debug(struct sahara_context *context)
+{
+	if (context->rx_size != SAHARA_MEM_DEBUG_LENGTH) {
+		dev_err(&context->mhi_dev->dev,
+			"Malformed memory debug transfer - size %zu\n", context->rx_size);
+		return;
+	}
+
+	dev_dbg(&context->mhi_dev->dev,
+		"MEMORY DEBUG cmd received. length:%d table_address:%#x table_length:%#x\n",
+		le32_to_cpu(context->rx->length),
+		le32_to_cpu(context->rx->memory_debug.table_address),
+		le32_to_cpu(context->rx->memory_debug.table_length));
+
+	if (le32_to_cpu(context->rx->length) != SAHARA_MEM_DEBUG_LENGTH) {
+		dev_err(&context->mhi_dev->dev, "Malformed memory debug packet - length %d\n",
+			le32_to_cpu(context->rx->length));
+		return;
+	}
+
+	context->dump_table_address = le32_to_cpu(context->rx->memory_debug.table_address);
+	context->dump_table_length = le32_to_cpu(context->rx->memory_debug.table_length);
+
+	sahara_read_dump_table(context, true);
+}
+
+static void sahara_memory_debug64(struct sahara_context *context)
+{
+	dev_dbg(&context->mhi_dev->dev,
+		"MEMORY DEBUG64 cmd received. length:%d table_address:%#llx table_length:%#llx\n",
+		le32_to_cpu(context->rx->length),
+		le64_to_cpu(context->rx->memory_debug64.table_address),
+		le64_to_cpu(context->rx->memory_debug64.table_length));
+
+	if (le32_to_cpu(context->rx->length) != SAHARA_MEM_DEBUG64_LENGTH) {
+		dev_err(&context->mhi_dev->dev, "Malformed memory debug64 packet - length %d\n",
+			le32_to_cpu(context->rx->length));
+		return;
+	}
+
+	context->dump_table_address = le64_to_cpu(context->rx->memory_debug64.table_address);
+	context->dump_table_length = le64_to_cpu(context->rx->memory_debug64.table_length);
+
+	sahara_read_dump_table(context, false);
 }
 
 static void sahara_processing(struct work_struct *work)
@@ -857,6 +950,9 @@ static void sahara_processing(struct work_struct *work)
 	case SAHARA_RESET_RESP_CMD:
 		/* Intentional do nothing as we don't need to exit an app */
 		break;
+	case SAHARA_MEM_DEBUG_CMD:
+		sahara_memory_debug(context);
+		break;
 	case SAHARA_MEM_DEBUG64_CMD:
 		sahara_memory_debug64(context);
 		break;
@@ -875,30 +971,69 @@ static void sahara_processing(struct work_struct *work)
 		dev_err(&context->mhi_dev->dev, "Unable to requeue rx buf %d\n", ret);
 }
 
+/*
+ * Decode entry @i of the device's dump table, in the width the memory debug
+ * command selected, into the host-order format handed to userspace. strscpy()
+ * terminates the strings, which the device is not trusted to do.
+ */
+static void sahara_get_table_entry(struct sahara_context *context, u64 i,
+				   struct sahara_dump_table_entry *out)
+{
+	if (context->mem_dump_32bit) {
+		struct sahara_debug_table_entry *in =
+			(struct sahara_debug_table_entry *)context->rx + i;
+
+		out->type = le32_to_cpu(in->type);
+		out->address = le32_to_cpu(in->address);
+		out->length = le32_to_cpu(in->length);
+		strscpy(out->description, in->description);
+		strscpy(out->filename, in->filename);
+	} else {
+		struct sahara_debug_table_entry64 *in =
+			(struct sahara_debug_table_entry64 *)context->rx + i;
+
+		out->type = le64_to_cpu(in->type);
+		out->address = le64_to_cpu(in->address);
+		out->length = le64_to_cpu(in->length);
+		strscpy(out->description, in->description);
+		strscpy(out->filename, in->filename);
+	}
+}
+
 static void sahara_parse_dump_table(struct sahara_context *context)
 {
 	struct sahara_dump_table_entry *image_out_table;
-	struct sahara_debug_table_entry64 *dev_table;
 	struct sahara_memory_dump_meta_v1 *dump_meta;
+	struct sahara_dump_table_entry entry;
 	u64 table_nents;
 	u64 dump_length;
 	u64 mul_bytes;
 	int ret;
 	u64 i;
 
-	table_nents = context->dump_table_length / sizeof(*dev_table);
+	table_nents = context->dump_table_length /
+		      sahara_table_entry_size(context->mem_dump_32bit);
 	context->dump_images_left = table_nents;
 	dump_length = 0;
 
-	dev_table = (struct sahara_debug_table_entry64 *)(context->rx);
 	for (i = 0; i < table_nents; ++i) {
-		/* Do not trust the device, ensure the strings are terminated */
-		dev_table[i].description[SAHARA_TABLE_ENTRY_STR_LEN - 1] = 0;
-		dev_table[i].filename[SAHARA_TABLE_ENTRY_STR_LEN - 1] = 0;
+		sahara_get_table_entry(context, i, &entry);
+
+		/*
+		 * A 32-bit request cannot express a region that runs past 4 GiB,
+		 * so reject the whole dump instead of failing part way through
+		 * reading it.
+		 */
+		if (context->mem_dump_32bit &&
+		    range_end_overflows_t(u64, entry.address, entry.length, BIT_ULL(32))) {
+			dev_err(&context->mhi_dev->dev,
+				"Dump region %#llx+%#llx leaves the 32-bit address space\n",
+				entry.address, entry.length);
+			sahara_send_reset(context);
+			return;
+		}
 
-		if (check_add_overflow(dump_length,
-				       le64_to_cpu(dev_table[i].length),
-				       &dump_length)) {
+		if (check_add_overflow(dump_length, entry.length, &dump_length)) {
 			/* Discard the dump */
 			sahara_send_reset(context);
 			return;
@@ -906,12 +1041,8 @@ static void sahara_parse_dump_table(struct sahara_context *context)
 
 		dev_dbg(&context->mhi_dev->dev,
 			"Memory dump table entry %lld type: %lld address: %#llx length: %#llx description: \"%s\" filename \"%s\"\n",
-			i,
-			le64_to_cpu(dev_table[i].type),
-			le64_to_cpu(dev_table[i].address),
-			le64_to_cpu(dev_table[i].length),
-			dev_table[i].description,
-			dev_table[i].filename);
+			i, entry.type, entry.address, entry.length, entry.description,
+			entry.filename);
 	}
 
 	if (check_add_overflow(dump_length, (u64)sizeof(*dump_meta), &dump_length)) {
@@ -924,7 +1055,9 @@ static void sahara_parse_dump_table(struct sahara_context *context)
 		sahara_send_reset(context);
 		return;
 	}
-	if (check_add_overflow(dump_length, mul_bytes, &dump_length)) {
+	/* The dump size is 64-bit on the wire, but vzalloc() takes a size_t */
+	if (check_add_overflow(dump_length, mul_bytes, &dump_length) ||
+	    overflows_type(dump_length, size_t)) {
 		/* Discard the dump */
 		sahara_send_reset(context);
 		return;
@@ -943,19 +1076,16 @@ static void sahara_parse_dump_table(struct sahara_context *context)
 	dump_meta->magic = SAHARA_DUMP_V1_MAGIC;
 	dump_meta->version = SAHARA_DUMP_V1_VER;
 	dump_meta->dump_size = dump_length;
-	dump_meta->table_size = context->dump_table_length;
+	/*
+	 * The userspace-visible table always uses the 64-bit entry format;
+	 * dump_table_length is the on-wire size, which is smaller when the
+	 * device spoke the 32-bit protocol.
+	 */
+	dump_meta->table_size = mul_bytes;
 
 	image_out_table = context->mem_dump + sizeof(*dump_meta);
-	for (i = 0; i < table_nents; ++i) {
-		image_out_table[i].type = le64_to_cpu(dev_table[i].type);
-		image_out_table[i].address = le64_to_cpu(dev_table[i].address);
-		image_out_table[i].length = le64_to_cpu(dev_table[i].length);
-		strscpy(image_out_table[i].description, dev_table[i].description,
-			SAHARA_TABLE_ENTRY_STR_LEN);
-		strscpy(image_out_table[i].filename,
-			dev_table[i].filename,
-			SAHARA_TABLE_ENTRY_STR_LEN);
-	}
+	for (i = 0; i < table_nents; ++i)
+		sahara_get_table_entry(context, i, &image_out_table[i]);
 
 	context->mem_dump_freespace = &image_out_table[i];
 
@@ -971,15 +1101,9 @@ static void sahara_parse_dump_table(struct sahara_context *context)
 
 	context->dump_image_offset = dump_length;
 
-	context->tx[0]->cmd = cpu_to_le32(SAHARA_MEM_READ64_CMD);
-	context->tx[0]->length = cpu_to_le32(SAHARA_MEM_READ64_LENGTH);
-	context->tx[0]->memory_read64.memory_address = cpu_to_le64(context->dump_image->address);
-	context->tx[0]->memory_read64.memory_length = cpu_to_le64(dump_length);
-
 	context->rx_size_requested = dump_length;
 
-	ret = mhi_queue_buf(context->mhi_dev, DMA_TO_DEVICE, context->tx[0],
-			    SAHARA_MEM_READ64_LENGTH, MHI_EOT);
+	ret = sahara_queue_memory_read(context, context->dump_image->address, dump_length);
 	if (ret)
 		dev_err(&context->mhi_dev->dev, "Unable to send read for dump content %d\n", ret);
 }
@@ -1017,17 +1141,13 @@ static void sahara_parse_dump_image(struct sahara_context *context)
 	if (dump_length == SAHARA_END_OF_IMAGE_LENGTH)
 		dump_length = SAHARA_END_OF_IMAGE_LENGTH / 2;
 
-	context->tx[0]->cmd = cpu_to_le32(SAHARA_MEM_READ64_CMD);
-	context->tx[0]->length = cpu_to_le32(SAHARA_MEM_READ64_LENGTH);
-	context->tx[0]->memory_read64.memory_address =
-		cpu_to_le64(context->dump_image->address + context->dump_image_offset);
-	context->tx[0]->memory_read64.memory_length = cpu_to_le64(dump_length);
+	ret = sahara_queue_memory_read(context,
+				       context->dump_image->address + context->dump_image_offset,
+				       dump_length);
 
 	context->dump_image_offset += dump_length;
 	context->rx_size_requested = dump_length;
 
-	ret = mhi_queue_buf(context->mhi_dev, DMA_TO_DEVICE, context->tx[0],
-			    SAHARA_MEM_READ64_LENGTH, MHI_EOT);
 	if (ret)
 		dev_err(&context->mhi_dev->dev,
 			"Unable to send read for dump content %d\n", ret);

-- 
2.56.1

