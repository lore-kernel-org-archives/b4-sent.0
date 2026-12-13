From: Enzo Venturi <rx@enzoventuri.com>
Subject: [PATCH 0/4] kasan: share shadow pages for sparse vmalloc areas
Date: Sun, 13 Dec 2026 17:59:47 -0500
Message-Id: <20261213-kasan-sparse-shadow-v1-0-9d0de5194925@enzoventuri.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQqDMBBA4avIrB0wCVTpVcTFxIw6LUTJ+FMQ7
 960Lr/FeycoJ2GFZ3FC4l1U5phhygL6ieLIKCEbbGUfxhqHb1KKqAslZdSJwnygrw0NwXHjGgu
 5XBIP8vlf2+62bv7F/fpbwXV9AVd232l3AAAA
X-Change-ID: 20261213-kasan-sparse-shadow-b71afd3e8382
To: Andrey Ryabinin <ryabinin.a.a@gmail.com>, 
 Alexander Potapenko <glider@google.com>, 
 Andrey Konovalov <andreyknvl@gmail.com>, Dmitry Vyukov <dvyukov@google.com>, 
 Vincenzo Frascino <vincenzo.frascino@arm.com>, 
 Andrew Morton <akpm@linux-foundation.org>, Jonathan Corbet <corbet@lwn.net>, 
 Randy Dunlap <rdunlap@infradead.org>, Uladzislau Rezki <urezki@gmail.com>, 
 Alexei Starovoitov <ast@kernel.org>, Daniel Borkmann <daniel@iogearbox.net>, 
 Andrii Nakryiko <andrii@kernel.org>, Eduard Zingerman <eddyz87@gmail.com>, 
 Kumar Kartikeya Dwivedi <memxor@gmail.com>, 
 Martin KaFai Lau <martin.lau@linux.dev>, Song Liu <song@kernel.org>, 
 Yonghong Song <yonghong.song@linux.dev>, Jiri Olsa <jolsa@kernel.org>, 
 Emil Tsalapatis <emil@etsalapatis.com>, 
 Ihor Solodrai <ihor.solodrai@linux.dev>, Shuah Khan <shuah@kernel.org>
Cc: kasan-dev@googlegroups.com, linux-mm@kvack.org, 
 linux-doc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 bpf@vger.kernel.org, linux-kselftest@vger.kernel.org, 
 Enzo Venturi <rx@enzoventuri.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=3324; i=rx@enzoventuri.com;
 h=from:subject:message-id; bh=zKkuc1QwpxJjUbxDIkkhff7XXFxohHN9ofAOrNzJupE=;
 b=owGbwMvMwCUWa2A3rdeuehnjabUkhmx55ckbEusZ8+Pzf5xhzfJLyWFce1z5H5fn92W2GZcVv
 56IOMbbMZGFQYyLwVJMkeXz90Vus//kT+pteaQEM4eVCWSItEgDAxCwMPDlJuaVGukY6ZlqG+oZ
 Ahk6RgxcnAIw1TeaGRlePp+0+56gdq3n1rb3Xz+5ySxnlRY/0WWTLZgbm12ybeVLRoaDcy4siNA
 /udvtQtkfLh7rHepn1lQ6rk3LfCLHq7v4xhwmAA==
X-Developer-Key: i=rx@enzoventuri.com; a=openpgp;
 fpr=6610CDB0C745DECA18C5BECAD65DC95183336518
X-Endpoint-Received: by B4 Relay for rx@enzoventuri.com/default with auth_id=1866
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

VM_SPARSE (e6f798225a31) decoupled virtual address reservations from
physical data backing. Generic KASAN, however, still allocates shadow
for the entire reservation. For BPF arenas, this amounts to roughly
512 MiB of physical shadow per arena, even when empty. The resulting
memory pressure has required serializing arena selftests.

Share a single reservation-private shadow page across the interior of
eligible sparse vmalloc areas, retaining ordinary writable shadow at
the boundaries. Update the shared page in place during activation and
removal, preserving poisoning without replacing PTEs or adding data
TLB flushes.

Externally backed sparse areas must not require independent interior
shadow updates. Existing callers in BPF and s390 fit this restriction.
Areas requiring per-subrange shadow updates, including VM_SPARSE |
VM_ALLOC, retain ordinary shadow.

No new public vmalloc flags or changes to existing callers are needed.

Measured on x86-64 KVM (4 vCPUs, 4 KiB pages, Generic KASAN INLINE):

    Metric                         Upstream       Patched

    Leaf shadow per arena          512.1 MiB      8 KiB
    Shadow page tables             1 MiB          1 MiB
    Data page tables               8 MiB          8 MiB
    sizeof(struct vmap_area)       72 B           72 B

    16 arenas in 1.5 GiB guest     OOM            16/16
    Arena creation (p50)           85.35 ms       23.47 ms

    BPF allocation (p50)
      bpf_alloc_cold               4.86 us        5.02 us
      bpf_alloc_warm               3.62 us        3.54 us
      bpf_alloc_sparse_512         4.94 us        4.88 us
      bpf_alloc_dense_512          3.59 us        3.32 us

    test_vmalloc (1M iterations)
      fix_size_alloc_test          7.01-7.36 s    7.19-7.37 s
      full_fit_alloc_test          7.71-7.93 s    7.66-7.80 s

The patched guest retains about 1 GiB of free memory after creating
16 arenas.

Tested on x86-64 KVM with KASAN KUnit (lockdep enabled), BPF arena
selftests, lib/test_vmalloc.ko, and allocation fault injection.
Build-tested on x86-64, arm64, riscv, s390, arm and UML.

Non-x86 runtime testing, sparse and smatch remain outstanding.

Parts of the implementation, tests and validation scripts were drafted
with an AI coding assistant and verified locally.

---
Enzo Venturi (4):
      kasan: support shared vmalloc shadow pages
      mm/vmalloc: use shared shadow for sparse areas
      kasan: test shared vmalloc shadow
      selftests/bpf: test arenas with shared KASAN shadow

 Documentation/dev-tools/kasan.rst                  |  19 +
 include/linux/kasan.h                              |  66 ++++
 include/linux/vmalloc.h                            |  15 +-
 mm/kasan/kasan_test_c.c                            | 424 +++++++++++++++++++++
 mm/kasan/shadow.c                                  | 262 ++++++++++++-
 mm/vmalloc.c                                       |  61 ++-
 .../selftests/bpf/prog_tests/arena_shadow.c        | 118 ++++++
 tools/testing/selftests/bpf/progs/arena_shadow.c   |  66 ++++
 8 files changed, 1019 insertions(+), 12 deletions(-)
---
base-commit: 54e3802a0d7f58b8f0c0a79a58d01814961da899
change-id: 20261213-kasan-sparse-shadow-b71afd3e8382

Best regards,
--  
Enzo Venturi <rx@enzoventuri.com>

