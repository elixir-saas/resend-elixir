defmodule Resend.EmailsTest do
  use Resend.TestCase

  import ExUnit.CaptureLog

  alias Resend.ClientMock

  setup :setup_env

  describe "/emails" do
    test "Sends an email with a text body", context do
      to = context.to
      from = context.from
      subject = "Test Email"
      text = "Testing Resend"
      headers = %{"x-test-header" => "resend-elixir"}

      ClientMock.mock_request(context,
        method: :post,
        path: "/emails",
        response: %{"id" => context.sent_email_id},
        assert_body: fn body ->
          assert body["to"] == to
          assert body["from"] == from
          assert body["subject"] == subject
          assert body["text"] == text
          assert body["headers"] == headers
        end
      )

      opts = %{
        to: to,
        subject: subject,
        from: from,
        text: text,
        headers: headers
      }

      assert {:ok, %Resend.Emails.Email{}} = Resend.Emails.send(opts)
    end

    test "Gets an email by ID", context do
      email_id = context.sent_email_id
      to = context.to
      from = context.from

      ClientMock.mock_request(context,
        method: :get,
        path: "/emails/#{email_id}",
        response: %{
          "id" => email_id,
          "from" => from,
          "to" => [to],
          "subject" => "Test Email",
          "text" => "Testing Resend",
          "last_event" => "delivered",
          "created_at" => "2023-06-01T00:00:00.000Z"
        }
      )

      assert {:ok, %Resend.Emails.Email{id: ^email_id, to: [^to], from: ^from}} =
               Resend.Emails.get(email_id)
    end

    if not live_mode?() do
      test "Returns an error", context do
        email_id = context.sent_email_id

        ClientMock.mock_request(context,
          method: :get,
          path: "/emails/#{email_id}",
          status: 401,
          response: %{
            "message" => "This API key is restricted to only send emails",
            "name" => "restricted_api_key",
            "statusCode" => 401
          }
        )

        capture_log(fn ->
          assert {:error, %Resend.Error{name: "restricted_api_key", status_code: 401}} =
                   Resend.Emails.get(email_id)
        end)
      end
    end

    test "Attachment struct accepts content_id field" do
      attachment = %Resend.Emails.Attachment{
        filename: "logo.jpg",
        content: "base64data",
        content_type: "image/jpeg",
        content_id: "logo-image"
      }

      assert attachment.content_id == "logo-image"
    end

    test "Attachment.cast/1 includes content_id from map" do
      map = %{
        "filename" => "logo.jpg",
        "content" => "base64data",
        "content_type" => "image/jpeg",
        "content_id" => "logo-image"
      }

      attachment = Resend.Emails.Attachment.cast(map)

      assert attachment.content_id == "logo-image"
    end

    test "Jason encoding includes content_id" do
      attachment = %Resend.Emails.Attachment{
        filename: "logo.jpg",
        content: "base64data",
        content_id: "logo-image"
      }

      json = Jason.encode!(attachment)
      decoded = Jason.decode!(json)

      assert decoded["content_id"] == "logo-image"
    end

    test "Handles nil content_id gracefully" do
      attachment = %Resend.Emails.Attachment{
        filename: "document.pdf",
        content: "base64data"
        # content_id is nil
      }

      json = Jason.encode!(attachment)
      # Should encode without errors
      assert is_binary(json)

      decoded = Jason.decode!(json)
      # Resend rejects `null` for content_id, so nil fields must be omitted
      refute Map.has_key?(decoded, "content_id")
    end

    test "Sends regular (non-inline) Swoosh attachment without content_id", context do
      email =
        Swoosh.Email.new()
        |> Swoosh.Email.to(context.to)
        |> Swoosh.Email.from(context.from)
        |> Swoosh.Email.subject("Invite")
        |> Swoosh.Email.text_body("See attached")
        |> Swoosh.Email.attachment(
          Swoosh.Attachment.new(
            {:data, "BEGIN:VCALENDAR"},
            filename: "invite.ics",
            content_type: "text/calendar"
          )
        )

      Req.Test.stub(Resend.ReqStub, fn conn ->
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        body = Jason.decode!(body)

        # Resend rejects `"content_id": null`, so the key must be absent
        assert [attachment] = body["attachments"]
        refute Map.has_key?(attachment, "content_id")
        refute Map.has_key?(attachment, "path")
        assert attachment["filename"] == "invite.ics"

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.send_resp(200, Jason.encode!(%{"id" => context.sent_email_id}))
      end)

      assert {:ok, _} = Resend.Swoosh.Adapter.deliver(email, api_key: context.api_key)
    end

    test "Swoosh adapter passes Resend provider options", context do
      email =
        Swoosh.Email.new()
        |> Swoosh.Email.to(context.to)
        |> Swoosh.Email.from(context.from)
        |> Swoosh.Email.put_provider_option(:template, %{
          id: "order-confirmation",
          variables: %{PRODUCT: "Vintage Macintosh", PRICE: 499}
        })
        |> Swoosh.Email.put_provider_option(:tags, [%{name: "category", value: "orders"}])
        |> Swoosh.Email.put_provider_option(:scheduled_at, "in 1 hour")
        |> Swoosh.Email.put_provider_option(:topic_id, "topic_123")
        |> Swoosh.Email.put_provider_option(:unknown, "ignored")

      Req.Test.stub(Resend.ReqStub, fn conn ->
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        body = Jason.decode!(body)

        assert body["template"] == %{
                 "id" => "order-confirmation",
                 "variables" => %{"PRODUCT" => "Vintage Macintosh", "PRICE" => 499}
               }

        assert body["tags"] == [%{"name" => "category", "value" => "orders"}]
        assert body["scheduled_at"] == "in 1 hour"
        assert body["topic_id"] == "topic_123"
        refute Map.has_key?(body, "unknown")
        refute Map.has_key?(body, "html")
        refute Map.has_key?(body, "text")

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.send_resp(200, Jason.encode!(%{"id" => context.sent_email_id}))
      end)

      assert {:ok, _} = Resend.Swoosh.Adapter.deliver(email, api_key: context.api_key)
    end

    test "Sends email with inline attachment via Swoosh adapter", context do
      # Create Swoosh email with inline attachment
      email =
        Swoosh.Email.new()
        |> Swoosh.Email.to(context.to)
        |> Swoosh.Email.from(context.from)
        |> Swoosh.Email.subject("Test Inline Image")
        |> Swoosh.Email.html_body(~s|<img src="cid:test-logo">|)
        |> Swoosh.Email.attachment(
          Swoosh.Attachment.new(
            {:data, "fake_binary_data"},
            filename: "logo.jpg",
            content_type: "image/jpeg",
            type: :inline,
            cid: "test-logo"
          )
        )

      # Mock the API call and assert content_id is sent
      Req.Test.stub(Resend.ReqStub, fn conn ->
        assert conn.method == "POST"
        assert conn.request_path == "/emails"

        {:ok, body, conn} = Plug.Conn.read_body(conn)
        body = Jason.decode!(body)

        # Assert attachment has content_id from Swoosh cid
        assert [attachment] = body["attachments"]
        assert attachment["content_id"] == "test-logo"
        assert attachment["filename"] == "logo.jpg"
        assert attachment["content_type"] == "image/jpeg"

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.send_resp(200, Jason.encode!(%{"id" => context.sent_email_id}))
      end)

      # Deliver via Swoosh adapter
      config = [api_key: context.api_key]
      assert {:ok, _} = Resend.Swoosh.Adapter.deliver(email, config)
    end

    test "list/1 lists all sent emails", context do
      ClientMock.mock_request(context,
        method: :get,
        path: "/emails",
        response: %{
          "data" => [
            %{
              "id" => context.sent_email_id,
              "from" => context.from,
              "to" => [context.to],
              "subject" => "Test Email"
            },
            %{
              "id" => "email_987654321",
              "from" => context.from,
              "to" => ["other@example.com"],
              "subject" => "Another Email"
            }
          ]
        }
      )

      assert {:ok, %Resend.List{data: emails}} = Resend.Emails.list()
      assert length(emails) == 2
    end

    test "send_batch/2 sends multiple emails", context do
      Req.Test.stub(Resend.ReqStub, fn conn ->
        assert conn.method == "POST"
        assert conn.request_path == "/emails/batch"

        {:ok, body, conn} = Plug.Conn.read_body(conn)
        body = Jason.decode!(body)
        assert is_list(body)
        assert length(body) == 2

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.send_resp(
          200,
          Jason.encode!(%{
            "data" => [
              %{"id" => "email_1"},
              %{"id" => "email_2"}
            ]
          })
        )
      end)

      emails = [
        %{to: "user1@example.com", from: context.from, subject: "Email 1", text: "Hello 1"},
        %{to: "user2@example.com", from: context.from, subject: "Email 2", text: "Hello 2"}
      ]

      assert {:ok, %Resend.Emails.BatchResponse{data: [%{id: "email_1"}, %{id: "email_2"}]}} =
               Resend.Emails.send_batch(emails)
    end

    test "update/3 updates a scheduled email", context do
      scheduled_at = "2024-12-25T10:00:00.000Z"

      ClientMock.mock_request(context,
        method: :patch,
        path: "/emails/#{context.sent_email_id}",
        response: %{
          "id" => context.sent_email_id,
          "scheduled_at" => scheduled_at
        },
        assert_body: fn body ->
          assert body["scheduled_at"] == scheduled_at
        end
      )

      assert {:ok, %Resend.Emails.Email{id: id}} =
               Resend.Emails.update(context.sent_email_id, scheduled_at: scheduled_at)

      assert id == context.sent_email_id
    end

    test "cancel/2 cancels a scheduled email", context do
      ClientMock.mock_request(context,
        method: :post,
        path: "/emails/#{context.sent_email_id}/cancel",
        response: %{
          "id" => context.sent_email_id,
          "last_event" => "cancelled"
        }
      )

      assert {:ok, %Resend.Emails.Email{last_event: "cancelled"}} =
               Resend.Emails.cancel(context.sent_email_id)
    end

    test "list_attachments/2 lists attachments for an email", context do
      ClientMock.mock_request(context,
        method: :get,
        path: "/emails/#{context.sent_email_id}/attachments",
        response: %{
          "data" => [
            %{"filename" => "doc.pdf", "content_type" => "application/pdf"},
            %{"filename" => "image.png", "content_type" => "image/png"}
          ]
        }
      )

      assert {:ok, %Resend.List{data: attachments}} =
               Resend.Emails.list_attachments(context.sent_email_id)

      assert length(attachments) == 2
    end

    test "get_attachment/3 gets a specific attachment", context do
      attachment_id = "att_123456789"

      ClientMock.mock_request(context,
        method: :get,
        path: "/emails/#{context.sent_email_id}/attachments/#{attachment_id}",
        response: %{
          "filename" => "document.pdf",
          "content_type" => "application/pdf",
          "content" => "base64content"
        }
      )

      assert {:ok, %Resend.Emails.Attachment{filename: "document.pdf"}} =
               Resend.Emails.get_attachment(context.sent_email_id, attachment_id)
    end
  end
end
