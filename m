From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Sun, 13 Dec 2026 14:45:34 +0800
Subject: [PATCH 2/3] media: venus: hfi_parser: check counts against the
 remaining bytes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-venus-bounds-v1-2-3e2c1921ffad@gmail.com>
References: <20261213-venus-bounds-v1-0-3e2c1921ffad@gmail.com>
In-Reply-To: <20261213-venus-bounds-v1-0-3e2c1921ffad@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797144332; l=6094;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=2/n/oCSEvHpdcoEgG2LtjiBR4rMDfDT8GkD3RGSrxBE=;
 b=ChksyRSqKXICAyyNeeoXTJdxm3NpxxAhg4g7z6DrJHXaJLZYqrb9BO2EOzma8OdDZpptmsoWe
 BOWycBI96TuDJVvdjBRn6iLZ9kBgoLUwfzeEXMGHYQzgMGCspLtH1Xi
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

hfi_parser() checks only the fixed part of each property against the
remaining bytes. parse_caps(), parse_profile_level(), parse_alloc_mode()
and parse_raw_formats() then read as many entries as the firmware count
says. If the packet holds fewer entries, they read past its end. The
read stays inside pkt_buf and dbg_buf, so stale bytes end up in the
capability tables.

Pass the remaining bytes to these functions. Return -EINVAL when the
entries do not fit. hfi_parser() then fails the init, as it does for a
count above the maximum.

Found with a CodeQL-based static analysis tool. Reproduced in a
userspace harness under AddressSanitizer with an exact-size packet
buffer. Not tested on hardware.

Fixes: 1a73374a04e5 ("media: venus: hfi_parser: add common capability parser")
Reported-by: Sashiko <sashiko-bot@kernel.org>
Closes: https://lore.kernel.org/all/20260607113532.0CF801F00893@smtp.kernel.org/
Co-developed-by: Praveen Kakkolangara <praveen.kakkolangara@aumovio.com>
Signed-off-by: Praveen Kakkolangara <praveen.kakkolangara@aumovio.com>
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.

Only HFI v1 and v3 run this parser. A test on MSM8916 or MSM8996 would
be welcome.
---
 drivers/media/platform/qcom/venus/hfi_parser.c | 36 ++++++++++++++++++++------
 1 file changed, 28 insertions(+), 8 deletions(-)

diff --git a/drivers/media/platform/qcom/venus/hfi_parser.c b/drivers/media/platform/qcom/venus/hfi_parser.c
index d07845f37c55..71d67211fd08 100644
--- a/drivers/media/platform/qcom/venus/hfi_parser.c
+++ b/drivers/media/platform/qcom/venus/hfi_parser.c
@@ -65,7 +65,8 @@ fill_buf_mode(struct hfi_plat_caps *cap, const void *data, unsigned int num)
 }
 
 static int
-parse_alloc_mode(struct venus_core *core, u32 codecs, u32 domain, void *data)
+parse_alloc_mode(struct venus_core *core, u32 codecs, u32 domain, void *data,
+		 u32 rem_bytes)
 {
 	struct hfi_buffer_alloc_mode_supported *mode = data;
 	u32 num_entries = mode->num_entries;
@@ -74,6 +75,9 @@ parse_alloc_mode(struct venus_core *core, u32 codecs, u32 domain, void *data)
 	if (num_entries > MAX_ALLOC_MODE_ENTRIES)
 		return -EINVAL;
 
+	if (num_entries * sizeof(u32) + sizeof(*mode) > rem_bytes)
+		return -EINVAL;
+
 	type = mode->data;
 
 	while (num_entries--) {
@@ -101,7 +105,8 @@ static void fill_profile_level(struct hfi_plat_caps *cap, const void *data,
 }
 
 static int
-parse_profile_level(struct venus_core *core, u32 codecs, u32 domain, void *data)
+parse_profile_level(struct venus_core *core, u32 codecs, u32 domain, void *data,
+		    u32 rem_bytes)
 {
 	struct hfi_profile_level_supported *pl = data;
 	struct hfi_profile_level *proflevel = pl->profile_level;
@@ -110,6 +115,9 @@ parse_profile_level(struct venus_core *core, u32 codecs, u32 domain, void *data)
 	if (pl->profile_count > HFI_MAX_PROFILE_COUNT)
 		return -EINVAL;
 
+	if (pl->profile_count * sizeof(*proflevel) + sizeof(u32) > rem_bytes)
+		return -EINVAL;
+
 	memcpy(pl_arr, proflevel, pl->profile_count * sizeof(*proflevel));
 
 	for_each_codec(core->caps, ARRAY_SIZE(core->caps), codecs, domain,
@@ -131,7 +139,8 @@ fill_caps(struct hfi_plat_caps *cap, const void *data, unsigned int num)
 }
 
 static int
-parse_caps(struct venus_core *core, u32 codecs, u32 domain, void *data)
+parse_caps(struct venus_core *core, u32 codecs, u32 domain, void *data,
+	   u32 rem_bytes)
 {
 	struct hfi_capabilities *caps = data;
 	struct hfi_capability *cap = caps->data;
@@ -141,6 +150,9 @@ parse_caps(struct venus_core *core, u32 codecs, u32 domain, void *data)
 	if (num_caps > MAX_CAP_ENTRIES)
 		return -EINVAL;
 
+	if (num_caps * sizeof(*cap) + sizeof(u32) > rem_bytes)
+		return -EINVAL;
+
 	memcpy(caps_arr, cap, num_caps * sizeof(*cap));
 
 	for_each_codec(core->caps, ARRAY_SIZE(core->caps), codecs, domain,
@@ -162,7 +174,8 @@ static void fill_raw_fmts(struct hfi_plat_caps *cap, const void *fmts,
 }
 
 static int
-parse_raw_formats(struct venus_core *core, u32 codecs, u32 domain, void *data)
+parse_raw_formats(struct venus_core *core, u32 codecs, u32 domain, void *data,
+		  u32 rem_bytes)
 {
 	struct hfi_uncompressed_format_supported *fmt = data;
 	struct hfi_uncompressed_plane_info *pinfo = &fmt->plane_info;
@@ -174,6 +187,9 @@ parse_raw_formats(struct venus_core *core, u32 codecs, u32 domain, void *data)
 	u32 size = 2 * sizeof(u32);
 
 	while (entries) {
+		if (size + 2 * sizeof(u32) > rem_bytes)
+			return -EINVAL;
+
 		num_planes = pinfo->num_planes;
 
 		rawfmts[i].fmt = pinfo->format;
@@ -346,25 +362,29 @@ u32 hfi_parser(struct venus_core *core, struct venus_inst *inst, void *buf,
 			if (rem_bytes <= sizeof(struct hfi_uncompressed_format_supported))
 				return HFI_ERR_SYS_INSUFFICIENT_RESOURCES;
 
-			ret = parse_raw_formats(core, codecs, domain, payload);
+			ret = parse_raw_formats(core, codecs, domain, payload,
+						rem_bytes - sizeof(u32));
 			break;
 		case HFI_PROPERTY_PARAM_CAPABILITY_SUPPORTED:
 			if (rem_bytes <= sizeof(struct hfi_capabilities))
 				return HFI_ERR_SYS_INSUFFICIENT_RESOURCES;
 
-			ret = parse_caps(core, codecs, domain, payload);
+			ret = parse_caps(core, codecs, domain, payload,
+					 rem_bytes - sizeof(u32));
 			break;
 		case HFI_PROPERTY_PARAM_PROFILE_LEVEL_SUPPORTED:
 			if (rem_bytes <= sizeof(struct hfi_profile_level_supported))
 				return HFI_ERR_SYS_INSUFFICIENT_RESOURCES;
 
-			ret = parse_profile_level(core, codecs, domain, payload);
+			ret = parse_profile_level(core, codecs, domain, payload,
+						  rem_bytes - sizeof(u32));
 			break;
 		case HFI_PROPERTY_PARAM_BUFFER_ALLOC_MODE_SUPPORTED:
 			if (rem_bytes <= sizeof(struct hfi_buffer_alloc_mode_supported))
 				return HFI_ERR_SYS_INSUFFICIENT_RESOURCES;
 
-			ret = parse_alloc_mode(core, codecs, domain, payload);
+			ret = parse_alloc_mode(core, codecs, domain, payload,
+					       rem_bytes - sizeof(u32));
 			break;
 		default:
 			ret = sizeof(u32);

-- 
2.34.1

