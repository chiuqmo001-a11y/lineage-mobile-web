defmodule L1jLive.Layouts do
  @moduledoc """
  This module holds different layouts used by your application.

  See the `layouts` directory for all templates available.
  The "root" layout is a skeleton rendered as part of the
  application router. The "app" layout is set as the default
  layout on both `use L1jLive, :controller` and
  `use L1jLive, :live_view`.
  """
  use L1jLive, :html

  embed_templates("layouts/*")
end
