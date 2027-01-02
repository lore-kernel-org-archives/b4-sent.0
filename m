From: Emir Faruk Topal <topalemirfaruk1@gmail.com>
Subject: [PATCH v2 0/4] tools/mm/page_owner_sort: fix memory handling bugs
Date: Sat, 02 Jan 2027 14:45:26 +0300
Message-Id: <20270102-b4-page-owner-sort-fixes-v2-0-98ae62354c64@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAFbjOGsC/42NSw6CMBCGr0K6dkynkNa48h6GRalTqBFKOogaw
 t0teAGX3/9cBFMKxOJcLCLRHDjEIYM6FMJ1dmgJwi2zUFIZiVJBU8FosxxfAyXgmCbw4U0MSN6
 g11iiViLXx0S7kdvX+sf8bO7kpm1vS3SBp5g++/eMW+6PmxlBQmMrb5w+Ga3KS9vb8Di62It6X
 dcvZUcFiNIAAAA=
X-Change-ID: 20270102-b4-page-owner-sort-fixes-1ef71f613162
To: vbabka@kernel.org, akpm@linux-foundation.org, hannes@cmpxchg.org, 
 david@kernel.org
Cc: caoyixuan2019@email.szu.edu.cn, linux-mm@kvack.org, audra@redhat.com, 
 topalemirfaruk1@gmail.com, ziy@nvidia.com, surenb@google.com, 
 mhocko@suse.com, brendan.jackman@linux.dev, liam@infradead.org, 
 rppt@kernel.org, aquini@redhat.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798890327; l=1202;
 i=topalemirfaruk1@gmail.com; s=20270102; h=from:subject:message-id;
 bh=ZVpYc7MjjtLI2szVDE4DQvwZ4E2+4RDN0QzOrneMgLc=;
 b=CPr3bYd4FEyV15O5COU9tH07ixPCNpIH39xJYIrY+0PTwwqBwKbtpJpuP7AiSS4lnKN9aY2O8
 8N6jIhlRvVJA4CWnDN9B1+pAlu7JW5CDEU5n6EnHq0xlORr3vilWBsa
X-Developer-Key: i=topalemirfaruk1@gmail.com; a=ed25519;
 pk=sJyGqxY2+7IhwfepHMbk+wkQRiIqWUk3jbsPfB4XWlc=
X-Endpoint-Received: by B4 Relay for topalemirfaruk1@gmail.com/20270102 with auth_id=2091
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series contains four fixes for tools/mm/page_owner_sort.c found
with AddressSanitizer: an out-of-bounds read of non-terminated record
text, an overlapping copy when stripping timestamps, a read before the
start of a record in get_allocator(), and the use of stale or
uninitialized data from ext_buf.

Signed-off-by: Emir Faruk Topal <linuxgundem@protonmail.com>
---
Changes in v2:
- Update author and Signed-off-by email address; no code changes.
v1: https://lore.kernel.org/linux-mm/20270102-b4-page-owner-sort-fixes-v1-0-ba4f7c687623@gmail.com/

---
Emir Faruk Topal (4):
      tools/mm/page_owner_sort: NUL-terminate record text before remove_pattern()
      tools/mm/page_owner_sort: use memmove() to strip the timestamp
      tools/mm/page_owner_sort: avoid reading before the record in get_allocator()
      tools/mm/page_owner_sort: reset the PFN line before reading each record

 tools/mm/page_owner_sort.c | 17 ++++++++++++-----
 1 file changed, 12 insertions(+), 5 deletions(-)
---
base-commit: 4282ca8931bb8199f569bb2bb46752b22b6b31f4
change-id: 20270102-b4-page-owner-sort-fixes-1ef71f613162

Best regards,
--  
Emir Faruk Topal <topalemirfaruk1@gmail.com>

