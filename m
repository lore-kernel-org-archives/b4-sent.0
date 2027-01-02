From: cross-blip <logoxtaow@proton.me>
Date: Sat, 02 Jan 2027 21:10:47 +0300
Subject: [PATCH RFC 1/4] platform/x86: hp-wmi: Support fixed-size WMI
 replies
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-omen-rfc-v1-1-d615a97180f3@proton.me>
References: <20270102-omen-rfc-v1-0-d615a97180f3@proton.me>
In-Reply-To: <20270102-omen-rfc-v1-0-d615a97180f3@proton.me>
To: Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>
Cc: platform-driver-x86@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798913477; l=4488;
 i=logoxtaow@proton.me; s=omen8a1a; h=from:subject:message-id;
 bh=dvjwuQLNpHFOTlmxjpEV8b7iccAyfqfq3hkL9ZL615I=;
 b=16fJ/jk5Vq04K/y+u4hYlA9pHsm5YBmYhpvGlrOWlQcJtemqAYq7qqTzFWDvUSqrVnjiUc5l6
 Jl81pPCDPQUCO649gJoYr4hfbIh0dtq8bDX7bJ4Add1gXI/fXCsSsJU
X-Developer-Key: i=logoxtaow@proton.me; a=ed25519;
 pk=IEZjTGVBJht+d7k1vbwGfrxEhdKeQjr8MPCEZSJtNZw=
X-Endpoint-Received: by B4 Relay for logoxtaow@proton.me/omen8a1a with auth_id=2100
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Reading GPU power settings before writing them back requires all
four bytes. A short reply padded with zeroes can otherwise look like
valid settings. A longer response may signal a different layout.

Provide an opt-in path that checks the PASS signature, status and
exact payload length. Zero the unused input bytes for these requests
and map firmware errors and positive transport errors to -EIO.
Reject a bad signature or payload length with -EPROTO when the
firmware reports success.

Keep the existing variable-length interface and firmware status
semantics for other requests. Reject a missing ACPI buffer or a
short header with -EINVAL on either path.

OpenAI Codex drafted the C changes, commit message and tests.

Signed-off-by: cross-blip <logoxtaow@proton.me>
---
 drivers/platform/x86/hp/hp-wmi.c | 36 +++++++++++++++++++++++++++---------
 1 file changed, 27 insertions(+), 9 deletions(-)

diff --git a/drivers/platform/x86/hp/hp-wmi.c b/drivers/platform/x86/hp/hp-wmi.c
index 2c242b121036..f226186d8cce 100644
--- a/drivers/platform/x86/hp/hp-wmi.c
+++ b/drivers/platform/x86/hp/hp-wmi.c
@@ -792,16 +792,18 @@ static inline int encode_outsize_for_pvsz(int outsize)
 }
 
 /*
- * hp_wmi_perform_query
+ * hp_wmi_query_internal
  *
  * query:	The commandtype (enum hp_wmi_commandtype)
- * write:	The command (enum hp_wmi_command)
+ * command:	The command (enum hp_wmi_command)
  * buffer:	Buffer used as input and/or output
  * insize:	Size of input buffer
  * outsize:	Size of output buffer
+ * strict:	Require PASS and the exact payload size for fixed-size replies.
  *
  * returns zero on success
- *         an HP WMI query specific error code (which is positive)
+ *         a positive HP firmware error code (-EIO for strict requests)
+ *         -EPROTO for bad signature or length with strict checks and zero status
  *         -EINVAL if the query was not successful at all
  *         -EINVAL if the output buffer size exceeds buffersize
  *
@@ -811,8 +813,8 @@ static inline int encode_outsize_for_pvsz(int outsize)
  *       buffer = kzalloc(128, GFP_KERNEL);
  *       ret = hp_wmi_perform_query(HPWMI_BATTERY_QUERY, HPWMI_READ, buffer, 1, 128)
  */
-static int hp_wmi_perform_query(int query, enum hp_wmi_command command,
-				void *buffer, int insize, int outsize)
+static int hp_wmi_query_internal(int query, enum hp_wmi_command command,
+				 void *buffer, int insize, int outsize, bool strict)
 {
 	struct acpi_buffer input, output = { ACPI_ALLOCATE_BUFFER, NULL };
 	struct bios_return *bios_return;
@@ -828,7 +830,7 @@ static int hp_wmi_perform_query(int query, enum hp_wmi_command command,
 
 	actual_insize = max(insize, 128);
 	bios_args_size = struct_size(args, data, actual_insize);
-	args = kmalloc(bios_args_size, GFP_KERNEL);
+	args = kmalloc(bios_args_size, GFP_KERNEL | (strict ? __GFP_ZERO : 0));
 	if (!args)
 		return -ENOMEM;
 
@@ -851,7 +853,7 @@ static int hp_wmi_perform_query(int query, enum hp_wmi_command command,
 		goto out_free;
 	}
 
-	if (obj->type != ACPI_TYPE_BUFFER ||
+	if (obj->type != ACPI_TYPE_BUFFER || !obj->buffer.pointer ||
 	    obj->buffer.length < sizeof(*bios_return)) {
 		pr_warn("query 0x%x returned wrong type or too small buffer\n", query);
 		ret = -EINVAL;
@@ -860,14 +862,24 @@ static int hp_wmi_perform_query(int query, enum hp_wmi_command command,
 
 	bios_return = (struct bios_return *)obj->buffer.pointer;
 	ret = bios_return->return_code;
-
 	if (ret) {
+		if (strict) {
+			ret = -EIO;
+			goto out_free;
+		}
 		if (ret != HPWMI_RET_UNKNOWN_COMMAND &&
 		    ret != HPWMI_RET_UNKNOWN_CMDTYPE)
 			pr_warn("query 0x%x returned error 0x%x\n", query, ret);
 		goto out_free;
 	}
 
+	/* HP returns the four bytes "PASS" on success. */
+	if (strict && (bios_return->sigpass != 0x53534150 ||
+		       obj->buffer.length != sizeof(*bios_return) + outsize)) {
+		ret = -EPROTO;
+		goto out_free;
+	}
+
 	/* Ignore output data of zero size */
 	if (!outsize)
 		goto out_free;
@@ -879,7 +891,13 @@ static int hp_wmi_perform_query(int query, enum hp_wmi_command command,
 out_free:
 	kfree(obj);
 	kfree(args);
-	return ret;
+	return strict && ret > 0 ? -EIO : ret;
+}
+
+static int hp_wmi_perform_query(int query, enum hp_wmi_command command,
+				void *buffer, int insize, int outsize)
+{
+	return hp_wmi_query_internal(query, command, buffer, insize, outsize, false);
 }
 
 /*

-- 
2.98.0

