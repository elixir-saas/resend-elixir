defmodule Resend.Emails.Attachment do
  @moduledoc """
  Resend Email Attachment struct.
  """
  @behaviour Resend.Castable

  @type t() :: %__MODULE__{
          content: String.t() | nil,
          content_type: String.t() | nil,
          filename: String.t() | nil,
          content_id: String.t() | nil,
          path: String.t() | nil
        }

  defstruct [
    :content,
    :content_type,
    :filename,
    :content_id,
    :path
  ]

  @impl true
  def cast(map) do
    %__MODULE__{
      content: map["content"],
      content_type: map["content_type"],
      filename: map["filename"],
      content_id: map["content_id"],
      path: map["path"]
    }
  end

  # Resend rejects `null` for optional string fields (e.g. `content_id` on a
  # regular, non-inline attachment), so nil fields are omitted from the payload.
  defimpl Jason.Encoder do
    def encode(attachment, opts) do
      attachment
      |> Map.from_struct()
      |> Enum.reject(fn {_key, value} -> is_nil(value) end)
      |> Map.new()
      |> Jason.Encode.map(opts)
    end
  end
end
