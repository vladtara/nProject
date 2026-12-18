package cmd

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"net/http/httptest"
	"os"
	"time"

	"github.com/spf13/cobra"
	"github.com/vladtara/new-project/kbot/internal/bot"
	tele "gopkg.in/telebot.v4"
)

// The chart can exercise the real handler without sending anything to Telegram.
func newDemoCommand() *cobra.Command {
	var once bool
	cmd := &cobra.Command{
		Use:   "demo",
		Short: "Verify /version against a loopback Telegram API",
		Args:  cobra.NoArgs,
		RunE: func(cmd *cobra.Command, _ []string) error {
			if os.Getenv("TELE_TOKEN") != "offline" {
				return errors.New("demo requires the offline placeholder")
			}
			for {
				if err := demoVersion(); err != nil {
					return err
				}
				fmt.Fprintln(cmd.OutOrStdout(), "Demo reply verified: kbot "+version)
				if once {
					return nil
				}
				select {
				case <-cmd.Context().Done():
					return nil
				case <-time.After(time.Minute):
				}
			}
		},
	}
	cmd.Flags().BoolVar(&once, "once", false, "Exit after one check")
	return cmd
}

func demoVersion() error {
	reply := make(chan string, 1)
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		var message struct{ Text string }
		if r.URL.Path != "/botoffline/sendMessage" || json.NewDecoder(r.Body).Decode(&message) != nil {
			http.Error(w, "unexpected request", http.StatusBadRequest)
			return
		}
		reply <- message.Text
		fmt.Fprint(w, `{"ok":true,"result":{"message_id":1,"chat":{"id":1,"type":"private"}}}`)
	}))
	defer server.Close()
	b, err := tele.NewBot(tele.Settings{
		URL: server.URL, Token: "offline", Offline: true, Synchronous: true,
		Client: &http.Client{Timeout: 5 * time.Second},
	})
	if err != nil {
		return err
	}
	bot.Register(b, version)
	b.ProcessUpdate(tele.Update{Message: &tele.Message{
		Text: "/version", Chat: &tele.Chat{ID: 1, Type: tele.ChatPrivate}, Sender: &tele.User{ID: 1},
	}})
	select {
	case got := <-reply:
		if got == "kbot "+version {
			return nil
		}
	default:
	}
	return errors.New("unexpected demo reply")
}
