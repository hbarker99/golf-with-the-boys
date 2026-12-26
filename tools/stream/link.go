package main

import (
	"bufio"
	"encoding/binary"
	"encoding/json"
	"io"
	"net"
	"sync"
)

// The game listens on this computer, starts this program and waits for it to connect.
// Everything between them is a letter, a length and that many bytes:
//
//	J  a message, as JSON with a "t" that says what it is
//	V  a picture, as red, green, blue and nothing, a byte each (only when asked for)
//	A  sound, as stereo samples, each a 32 bit decimal
const mostBytes = 1 << 22

type link struct {
	conn net.Conn
	lock sync.Mutex
}

func dialGame(address, token string) (*link, error) {
	conn, err := net.Dial("tcp", address)
	if err != nil {
		return nil, err
	}
	made := &link{conn: conn}
	return made, made.send(map[string]any{"t": "hello", "token": token})
}

func (l *link) send(message any) error {
	body, err := json.Marshal(message)
	if err != nil {
		return err
	}
	l.lock.Lock()
	defer l.lock.Unlock()
	head := make([]byte, 5, 5+len(body))
	head[0] = 'J'
	binary.LittleEndian.PutUint32(head[1:], uint32(len(body)))
	_, err = l.conn.Write(append(head, body...))
	return err
}

// Gives back once the game has gone.
func (l *link) listen(message func(map[string]json.RawMessage), sound, picture func([]byte)) error {
	in := bufio.NewReaderSize(l.conn, 1<<16)
	head := make([]byte, 5)
	for {
		if _, err := io.ReadFull(in, head); err != nil {
			return err
		}
		size := binary.LittleEndian.Uint32(head[1:])
		if size > mostBytes {
			return io.ErrUnexpectedEOF
		}
		body := make([]byte, size)
		if _, err := io.ReadFull(in, body); err != nil {
			return err
		}
		switch head[0] {
		case 'J':
			var parts map[string]json.RawMessage
			if json.Unmarshal(body, &parts) == nil {
				message(parts)
			}
		case 'A':
			sound(body)
		case 'V':
			picture(body)
		}
	}
}
