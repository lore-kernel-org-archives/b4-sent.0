From: bob <bobmcd@tuta.io>
Date: Thu, 03 Dec 2026 01:25:46 +0530
Subject: [PATCH] drm/amd/ras: fix heap overflow when appending bad page
 records
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-fix-u2-amdgpu-ras-umc-overflow-v1-1-ca3149ac7f69@tuta.io>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yXNQQ6CMBCF4auQWTsJHYOmXsW4KO0UxwglHYsmh
 LtTdfkt3v9WUM7CCpdmhcyLqKSpwhwa8Hc3DYwSqoFaOhlqjxjlg4XQjWGYC2anWEaPaeEcn+m
 N595Z25lgIxHUyJy5Ln4H19vfWvoH+9e3Ctu2A7YxVg6CAAAA
X-Change-ID: 20261203-fix-u2-amdgpu-ras-umc-overflow-7ba9951d9f22
To: Alex Deucher <alexander.deucher@amd.com>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 YiPeng Chai <YiPeng.Chai@amd.com>, Tao Zhou <tao.zhou1@amd.com>
Cc: amd-gfx@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 bob <bobmcd@tuta.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796241347; l=3034;
 i=bobmcd@tuta.io; s=bobkernel; h=from:subject:message-id;
 bh=GV02NNraT4eD+rCabkggQVwLS/5mmKod1QMqIHPgy9M=;
 b=jW/XDfys9qsXQOv+mk2vpNtxloHUqQjobUysMuo7skyaf/VAWj3T2XShw8pm30dC2NjhTdrWy
 DyFOJri/6+EBecVa7ePra7CFUITypuVcA4H/wiMdh892VfAQP4r0avg
X-Developer-Key: i=bobmcd@tuta.io; a=ed25519;
 pk=1I3MOmmgXLU7ne0uZsAkBoECke8R/Utq8jOgu673kT8=
X-Endpoint-Received: by B4 Relay for bobmcd@tuta.io/bobkernel with auth_id=1726
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ras_umc_update_eeprom_ram_data() appends nr_page_pfns records to
data->bps, a heap array that ras_umc_realloc_err_data_space() grows in
steps aligned to 512 entries. It only reallocates when space_left is
exactly zero, which is enough only if every append is a power of two that
divides the allocation size, so that space_left always reaches zero
before the next append.

Commit 6cd157c105a0 ("drm/amd/ras: filter out invalid pages from
extended page addresses") made ras_umc_expand_row_pages() return only
the addresses that pass the sanity check, so the number of pages per
record can be any value from 1 to max_pages_per_row (16 or 128). With
0 < space_left < nr_page_pfns the check does not fire and the loop
writes past the end of data->bps. space_left (an int) then goes negative,
so "!space_left" never holds again and every following record writes
further beyond the allocation, by up to max_pages_per_row - 1 entries
each.

For example, after the array is filled up to 500 of 512 entries, a record
that yields 16 valid pages writes entries 500..515 into an array of 512.

The function is reached while loading the bad page records from the EEPROM
at probe time (ras_umc_load_bad_pages()) and when a new bad page is
added at runtime (ras_umc_add_bad_pages()).

Reallocate whenever the remaining space is smaller than what is about to
be appended. ras_umc_realloc_err_data_space() adds at least 256 entries
(ALIGN(old + 256, 512) - old >= 256), more than the at most 128 entries
of one record, so a single reallocation is enough.

This issue was found by manual code review with the help of an AI coding
assistant (Claude Opus 5.5), which also drafted this patch. It has been
compile-tested with W=1 and smatch on x86_64 allmodconfig (no new
warnings). It has not been runtime-tested: it needs a UniRAS-capable GPU
(UMC v12/v13/v15) with suitable bad page records, and no reproducer
was built.

Fixes: 6cd157c105a0 ("drm/amd/ras: filter out invalid pages from extended page addresses")
Signed-off-by: bob <bobmcd@tuta.io>
---
drm/amd/ras: fix heap overflow when appending bad page records
---
 drivers/gpu/drm/amd/ras/core/ras_umc.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/gpu/drm/amd/ras/core/ras_umc.c b/drivers/gpu/drm/amd/ras/core/ras_umc.c
index 78560467ee84..b143a5a871e8 100644
--- a/drivers/gpu/drm/amd/ras/core/ras_umc.c
+++ b/drivers/gpu/drm/amd/ras/core/ras_umc.c
@@ -670,8 +670,8 @@ static int ras_umc_update_eeprom_ram_data(struct ras_core_context *ras_core,
 	if (!nr_page_pfns)
 		return 0;
 
-	if (!data->space_left &&
-		ras_umc_realloc_err_data_space(ras_core, data, 256))
+	if (data->space_left < (int)nr_page_pfns &&
+	    ras_umc_realloc_err_data_space(ras_core, data, 256))
 		return -ENOMEM;
 
 	for (j = 0; j < nr_page_pfns; j++) {

---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261203-fix-u2-amdgpu-ras-umc-overflow-7ba9951d9f22

Best regards,
--  
bob <bobmcd@tuta.io>

