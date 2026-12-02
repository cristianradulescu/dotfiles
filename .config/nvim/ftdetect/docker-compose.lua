-- Docker Compose files. Neovim detects them as plain `yaml`, but the Docker
-- language server (and yamlls' compose schema) only attach to the
-- `yaml.docker-compose` filetype. The dotted filetype still loads yaml's
-- syntax, ftplugin and indent.
vim.filetype.add({
  filename = {
    ["compose.yaml"] = "yaml.docker-compose",
    ["compose.yml"] = "yaml.docker-compose",
    ["docker-compose.yaml"] = "yaml.docker-compose",
    ["docker-compose.yml"] = "yaml.docker-compose",
  },
  pattern = {
    -- Overrides and variants: compose.override.yaml, docker-compose.prod.yml, ...
    [".*/compose%.[^/]*%.ya?ml"] = "yaml.docker-compose",
    [".*/docker%-compose%.[^/]*%.ya?ml"] = "yaml.docker-compose",
  },
})
