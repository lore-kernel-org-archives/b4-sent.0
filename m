From: bob <bobmcd@tuta.io>
Subject: [PATCH v2 0/2] drm/amdgpu: fix stale NPA PTEs and generation
 checks in UALink export cleanup
Date: Thu, 03 Dec 2026 01:53:08 +0530
Message-Id: <20261203-fix-u5-amdgpu-ualink-alias-gencount-v2-0-28b6d8de7c91@tuta.io>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/5WOSw6CMBRFt0I69pm2Cogj92EYlPKAp9KSfoiGs
 HcLrsDJTU5yfwvz6Ag9u2YLcziTJ2sSyEPG9KBMj0BtYia5LITkJ+joDTEHNbb9FCGqF5knJFU
 eejTaRhOgKy68rMqkecVS0+QwxfaVe/1jH5sH6rBVb46BfLDus9+Yxeb7b3EWIEBJFCXn56YS+
 hZiUEeyrF7X9QsHn9c25gAAAA==
X-Change-ID: 20261203-fix-u5-amdgpu-ualink-alias-gencount-f68079768059
To: Alex Deucher <alexander.deucher@amd.com>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Mukul Joshi <mukul.joshi@amd.com>, Felix Kuehling <felix.kuehling@amd.com>, 
 Harish Kasiviswanathan <Harish.Kasiviswanathan@amd.com>
Cc: amd-gfx@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 bob <bobmcd@tuta.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796242990; l=1838;
 i=bobmcd@tuta.io; s=bobkernel; h=from:subject:message-id;
 bh=uv5HpQVJV8tK1f/EMn1WDVqHnQsZ+2Bm3k/khv1R6yk=;
 b=Rbkaill1REPjgqgKEwRXsivXb3BT5Xlh6vUrHnhdYLHvZWrQeP/tv9x6Ac4zpKmUTGB8GDOrH
 QpHiOnRTVFcDTBcC0e39FFHSAQ0jAb24FC7fURJlQOY65qbukFeYNrY
X-Developer-Key: i=bobmcd@tuta.io; a=ed25519;
 pk=1I3MOmmgXLU7ne0uZsAkBoECke8R/Utq8jOgu673kT8=
X-Endpoint-Received: by B4 Relay for bobmcd@tuta.io/bobkernel with auth_id=1726
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Patch 2 is v1 of the generation count fix. The Sashiko review of v1
pointed out that making the per-remote check exact can skip the only
unmap of the shared NPA range in Source-Alias mode, and the BO is freed
anyway, leaving valid PTEs to freed VRAM in the NPA VM. The same happens
without patch 2 whenever no importer passes the check (for instance after
a failed TLB shootdown), and in Source-Ident mode for every importer
that is not ready.

Patch 1 makes amdgpu_ualink_unmap_all_npa_addr() walk the bitmap copy
the callers already free the NPA VA ranges with (the TLB shootdown has
cleared the bits of importers that are not ready by then), and unmap
every range in it whether or not the importer's connection is still
ready, so that patch 2 can no longer leave PTEs behind. This also answers the question I asked
below the cut in v1.

Neither patch has been runtime-tested (no UALink hardware); both are
compile-tested with W=1 on x86_64 allmodconfig.

---
Changes in v2:
- New patch 1: always unmap the exported NPA range(s) in
  amdgpu_ualink_unmap_all_npa_addr(), reported by Sashiko.
- Patch 2: drop the "does not change that policy" paragraph and explain
  why the stricter check no longer affects the unmap.
- Link to v1: https://patch.msgid.link/20261203-fix-u5-amdgpu-ualink-alias-gencount-v1-1-a2e17004b91c@tuta.io

---
bob (2):
      drm/amdgpu: unmap exported NPA ranges even if the importer is gone
      drm/amdgpu: use the per-remote UALink generation count in Source-Alias mode

 drivers/gpu/drm/amd/amdgpu/amdgpu_ualink.c | 50 +++++++++++++++++++++---------
 1 file changed, 36 insertions(+), 14 deletions(-)
---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261203-fix-u5-amdgpu-ualink-alias-gencount-f68079768059

Best regards,
--  
bob <bobmcd@tuta.io>

