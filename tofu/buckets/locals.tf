locals {
  # Per-tier S3 definitions: single source for endpoints and admin API addresses.
  # - endpoint: common external S3 endpoint, published to OpenBao at s3/<tier>/config
  # - api_endpoint: S3 API address tofu itself uses (CORS/website calls); tiers a-c
  # - admin:    Garage admin API used by tofu only (not published); tier d has none
  s3_tiers = {
    a = {
      endpoint     = "https://a.s3.alexlebens.dev"
      api_endpoint = "http://synology.alexlebens.dev:3900"
      admin        = { host = "synology.alexlebens.dev:3903", scheme = "http" }
      region       = "garage"
      path_style   = true
    }
    b = {
      endpoint     = "https://b.s3.alexlebens.dev"
      api_endpoint = "http://cluster-b.garage-b:3900"
      admin        = { host = "cluster-b.garage-b:3903", scheme = "http" }
      region       = "garage"
      path_style   = true
    }
    c = {
      endpoint     = "https://c.s3.alexlebens.dev"
      api_endpoint = "https://c.s3.alexlebens.dev"
      admin        = { host = "garage-ps10rp.boreal-beaufort.ts.net:3903", scheme = "http" }
      region       = "garage"
      path_style   = true
    }
    d = {
      endpoint   = "https://s3.us-east-005.backblazeb2.com"
      region     = "us-east-005"
      path_style = false
    }
  }

  # Base directory where cluster Helm charts are located
  clusters_dir = "${path.root}/../../clusters"

  # Find all values.yaml files across cluster app charts
  values_files = fileset(local.clusters_dir, "*/helm/*/values.yaml")

  # Archived S3 buckets retained after application teardown so OpenTofu does
  # not destroy historical backups on tiers A, B, C, or D.
  archived_s3_configs = {
    gitea = {
      enabled    = true
      bucketName = "gitea-assets"
      target     = "b"
      backups = {
        a = {
          enabled = true
          exclude = ["actions-cache/**"]
          cronJob = {
            schedule = "0 0 * * *"
          }
          destination = {
            bucketName = "gitea-assets"
          }
        }
        c = {
          enabled = true
          exclude = ["actions-cache/**"]
          cronJob = {
            schedule = "0 0 * * 0"
          }
          destination = {
            bucketName = "gitea-assets"
          }
        }
        d = {
          enabled = true
          exclude = ["actions-cache/**"]
          cronJob = {
            schedule = "0 0 * * 0"
          }
          destination = {
            bucketName = "gitea-assets-6670d003410bb125"
          }
          lifecycle = {
            disableVersioning        = true
            daysFromHidingToDeleting = 7
          }
        }
      }
    }
    kaneo = {
      enabled    = true
      bucketName = "kaneo-assets"
      target     = "b"
      cors = {
        enabled        = true
        allowedOrigins = ["https://kaneo.alexlebens.dev"]
        allowedMethods = ["GET", "PUT", "POST", "DELETE", "HEAD"]
      }
      backups = {
        a = {
          enabled  = true
          schedule = "15 3 * * *"
          destination = {
            bucketName = "kaneo-assets"
          }
        }
        c = {
          enabled  = true
          schedule = "30 2 * * 4"
          destination = {
            bucketName = "kaneo-assets"
          }
        }
        d = {
          enabled  = true
          schedule = "0 2 * * 4"
          destination = {
            bucketName = "kaneo-asssets-47edc3f232f2797f"
          }
          lifecycle = {
            disableVersioning        = true
            daysFromHidingToDeleting = 7
          }
        }
      }
    }
  }

  # Discover all charts with s3-bucket enabled and merge archived buckets
  discovered_s3_configs = merge(
    local.archived_s3_configs,
    {
      for f in local.values_files :
      (split("/", f)[0] == "cl01tl" ? split("/", f)[2] : "${split("/", f)[0]}-${split("/", f)[2]}") => yamldecode(file("${local.clusters_dir}/${f}"))["s3-bucket"]
      if try(yamldecode(file("${local.clusters_dir}/${f}"))["s3-bucket"].enabled, false)
    }
  )

  # Normalize configuration with sane defaults
  buckets = {
    for app, cfg in local.discovered_s3_configs : app => {
      app_name    = app
      bucket_name = coalesce(try(cfg.bucketName, null), app)

      # Target normalization: supports "a" / "a_ps02sn", "b" / "b_cl01tl", "c" / "c_ps10rp", "d" / "d_cs01bb"
      target = (
        contains(["a", "a_ps02sn", "synology-a", "synology_a"], try(cfg.target, "b")) ? "a_ps02sn" :
        contains(["b", "b_cl01tl", "cluster-b", "cluster_b", "garage-b", "garage_b", "b_garage_b"], try(cfg.target, "b")) ? "b_cl01tl" :
        contains(["c", "c_ps10rp"], try(cfg.target, "b")) ? "c_ps10rp" :
        contains(["d", "d_cs01bb", "backblaze"], try(cfg.target, "b")) ? "d_cs01bb" :
        try(cfg.target, "b_cl01tl")
      )

      website = {
        enabled        = try(cfg.website.enabled, false)
        index_document = try(cfg.website.indexDocument, "index.html")
        error_document = try(cfg.website.errorDocument, "error.html")
      }

      cors = {
        enabled         = try(cfg.cors.enabled, false)
        allowed_origins = try(cfg.cors.allowedOrigins, ["*"])
        allowed_methods = try(cfg.cors.allowedMethods, ["GET", "HEAD"])
        allowed_headers = try(cfg.cors.allowedHeaders, ["*"])
        expose_headers  = try(cfg.cors.exposeHeaders, ["ETag"])
        max_age_seconds = try(cfg.cors.maxAgeSeconds, 3600)
      }

      backups = {
        # Tier A: (ps02sn)
        a_ps02sn = {
          enabled = coalesce(
            try(cfg.backups.a.enabled, null),
            try(cfg.backups.a_ps02sn.enabled, null),
            try(cfg.backups.synology_a.enabled, null),
            false
          )
          schedule = coalesce(
            try(cfg.backups.a.schedule, null),
            try(cfg.backups.a_ps02sn.schedule, null),
            try(cfg.backups.synology_a.schedule, null),
            "0 3 * * *"
          )
          destination_bucket = coalesce(
            try(cfg.backups.a.destination.bucketName, null),
            try(cfg.backups.a_ps02sn.destination.bucketName, null),
            try(cfg.backups.synology_a.destination.bucketName, null),
            try(cfg.bucketName, null),
            app
          )
        }

        # Tier B: (cl01tl - garage-b)
        b_cl01tl = {
          enabled = coalesce(
            try(cfg.backups.b.enabled, null),
            try(cfg.backups.b_cl01tl.enabled, null),
            try(cfg.backups.cluster_b.enabled, null),
            false
          )
          schedule = coalesce(
            try(cfg.backups.b.schedule, null),
            try(cfg.backups.b_cl01tl.schedule, null),
            try(cfg.backups.cluster_b.schedule, null),
            "0 1 * * *"
          )
          destination_bucket = coalesce(
            try(cfg.backups.b.destination.bucketName, null),
            try(cfg.backups.b_cl01tl.destination.bucketName, null),
            try(cfg.backups.cluster_b.destination.bucketName, null),
            try(cfg.bucketName, null),
            app
          )
        }

        # Tier C: (ps10rp)
        c_ps10rp = {
          enabled = coalesce(
            try(cfg.backups.c.enabled, null),
            try(cfg.backups.c_ps10rp.enabled, null),
            false
          )
          schedule = coalesce(
            try(cfg.backups.c.schedule, null),
            try(cfg.backups.c_ps10rp.schedule, null),
            "0 4 * * *"
          )
          destination_bucket = coalesce(
            try(cfg.backups.c.destination.bucketName, null),
            try(cfg.backups.c_ps10rp.destination.bucketName, null),
            try(cfg.bucketName, null),
            app
          )
        }

        # Tier D: (cs01bb)
        d_cs01bb = {
          enabled = coalesce(
            try(cfg.backups.d.enabled, null),
            try(cfg.backups.d_cs01bb.enabled, null),
            try(cfg.backups.backblaze.enabled, null),
            false
          )
          schedule = coalesce(
            try(cfg.backups.d.schedule, null),
            try(cfg.backups.d_cs01bb.schedule, null),
            try(cfg.backups.backblaze.schedule, null),
            "0 2 * * *"
          )
          destination_bucket = coalesce(
            try(cfg.backups.d.destination.bucketName, null),
            try(cfg.backups.d_cs01bb.destination.bucketName, null),
            try(cfg.backups.backblaze.destination.bucketName, null),
            try(cfg.bucketName, null),
            app
          )
          lifecycle = {
            disable_versioning = coalesce(
              try(cfg.backups.d.lifecycle.disableVersioning, null),
              try(cfg.lifecycle.disableVersioning, null),
              false
            )
            days_from_hiding_to_deleting = try(
              tonumber(cfg.backups.d.lifecycle.daysFromHidingToDeleting),
              try(tonumber(cfg.lifecycle.daysFromHidingToDeleting), 1)
            )
            days_from_uploading_to_hiding = (
              try(cfg.backups.d.lifecycle.expireAfterDays, try(cfg.lifecycle.expireAfterDays, null)) != null ?
              tonumber(replace(tostring(try(cfg.backups.d.lifecycle.expireAfterDays, cfg.lifecycle.expireAfterDays)), "d", "")) :
              (
                coalesce(
                  try(cfg.backups.d.prune.enabled, null),
                  try(cfg.backups.d_cs01bb.prune.enabled, null),
                  try(cfg.backups.backblaze.prune.enabled, null),
                  false
                  ) ? tonumber(replace(coalesce(
                    try(cfg.backups.d.prune.ageToPrune, null),
                    try(cfg.backups.d_cs01bb.prune.ageToPrune, null),
                    try(cfg.backups.backblaze.prune.ageToPrune, null),
                    "90d"
                ), "d", "")) : null
              )
            )
          }
          prune = {
            enabled = coalesce(
              try(cfg.backups.d.prune.enabled, null),
              try(cfg.backups.d_cs01bb.prune.enabled, null),
              try(cfg.backups.backblaze.prune.enabled, null),
              false
            )
            age_to_prune = coalesce(
              try(cfg.backups.d.prune.ageToPrune, null),
              try(cfg.backups.d_cs01bb.prune.ageToPrune, null),
              try(cfg.backups.backblaze.prune.ageToPrune, null),
              "90d"
            )
          }
        }
      }
    }
  }

  # Filter buckets by placement tier (primary target or backup destination)
  a_ps02sn_buckets = {
    for k, v in local.buckets : k => v if v.target == "a_ps02sn" || v.backups.a_ps02sn.enabled
  }

  b_cl01tl_buckets = {
    for k, v in local.buckets : k => v if v.target == "b_cl01tl" || v.backups.b_cl01tl.enabled
  }

  c_ps10rp_buckets = {
    for k, v in local.buckets : k => v if v.target == "c_ps10rp" || v.backups.c_ps10rp.enabled
  }

  # Buckets requiring Tier D (Backblaze B2 cs01bb) offsite replication
  d_cs01bb_buckets = {
    for k, v in local.buckets : k => v if v.backups.d_cs01bb.enabled
  }

  # Buckets with CORS enabled (primary target only)
  cors_a_ps02sn_buckets = {
    for k, v in local.buckets : k => v if v.target == "a_ps02sn" && v.cors.enabled
  }

  cors_b_cl01tl_buckets = {
    for k, v in local.buckets : k => v if v.target == "b_cl01tl" && v.cors.enabled
  }

  # Buckets with Website enabled (primary target only)
  website_a_ps02sn_buckets = {
    for k, v in local.buckets : k => v if v.target == "a_ps02sn" && v.website.enabled
  }

  website_b_cl01tl_buckets = {
    for k, v in local.buckets : k => v if v.target == "b_cl01tl" && v.website.enabled
  }
}
