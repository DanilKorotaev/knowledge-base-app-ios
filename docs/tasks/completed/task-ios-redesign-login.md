# Редизайн: вход

**Эпик:** [task-epic-ios-redesign.md](../pending/task-epic-ios-redesign.md)  
**Кадры:** `Screen / Login server — Redesign`, `Screen / Login — Redesign`, `Screen / Login — Register`, `Screen / Login — Telegram`  
**Код:** `LoginView.swift`, `AuthSessionStore`  
**Сначала:** [палитра](../completed/task-ios-redesign-theme.md). Цвета только её токенами.  
**Верстать по:** кадрам из строки выше. Парный `Light / …` — те же размеры и расположение, его отдельно не собирать.

## Что меняется

Два шага остаются: адрес сервера, затем логин и пароль. Регистрация уже есть в коде (`Mode.register`), на кадре это отдельное состояние того же экрана.

- Над крупным заголовком «Server address» / «Sign in» / «Register» стоит значок книг. Шеврона нет.
- Поле пароля: глазик внутри поля справа, не отдельная кнопка под ним.
- Под основной кнопкой — «Sign in with Telegram».
- Кадр Telegram: та же форма и красный текст «This Telegram isn’t linked to an account. Sign in with your login and password.»
- Регистрация: заголовок Register, кнопка Create account, необязательный email, подсказка про сгенерированный пароль (`auth.register_password_footer`).

## Новое поведение: Telegram

Кнопка открывает браузерную сессию на `{server}/api/auth/telegram/oidc/start`. Возврат — одноразовый handoff, его меняют на токены через `POST /api/auth/telegram/oidc/exchange`.

Сервер пускает только уже привязанный Telegram. Коды для текста на экране: `link` (не привязан), `denied` (отменили), `unavailable` (не настроено). Новый аккаунт через Telegram не создаётся.

## Не делать

Убирать шаг с адресом сервера. На вебе его нет, в приложении он нужен.
