import { describe, it, expect, vi, beforeEach } from "vitest";
import { render, screen, fireEvent, waitFor } from "@testing-library/react";
import { LoginForm } from "@/components/forms/LoginForm";
import { NotificationProvider } from "@/components/ui/NotificationProvider";
import { userService } from "@/services/UserService";
import { User } from "@/models/User";

const mockPush = vi.fn();
const mockRefresh = vi.fn();

vi.mock("next/navigation", () => ({
  useRouter: () => ({
    push: mockPush,
    refresh: mockRefresh,
  }),
}));

vi.mock("@/services/UserService", () => ({
  userService: {
    login: vi.fn(),
  },
}));

describe("LoginForm Component", () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it("renders minimal required elements according to DESIGN.md", () => {
    render(
      <NotificationProvider>
        <LoginForm />
      </NotificationProvider>
    );

    // Minimal text: Connexion, Email, Mot de passe, Connexion button
    expect(
      screen.getByRole("heading", { level: 1, name: "Connexion" }),
    ).toBeInTheDocument();
    expect(screen.getByLabelText("Email")).toBeInTheDocument();
    expect(screen.getByLabelText("Mot de passe")).toBeInTheDocument();
    expect(
      screen.getByRole("button", { name: "Connexion" }),
    ).toBeInTheDocument();

    // Strict minimalism: no sign-up link or superfluous text
    expect(screen.queryByText(/inscri/i)).not.toBeInTheDocument();
    expect(screen.queryByText(/bienvenue/i)).not.toBeInTheDocument();
  });

  it("submits credentials and redirects to /secure on success", async () => {
    const mockUser = new User("usr-1", "admin@ecole.fr", "Ad", "Min", "DIRECTOR", true);
    vi.mocked(userService.login).mockResolvedValueOnce(mockUser);

    render(
      <NotificationProvider>
        <LoginForm />
      </NotificationProvider>
    );

    const emailInput = screen.getByLabelText("Email");
    const passwordInput = screen.getByLabelText("Mot de passe");
    const submitBtn = screen.getByRole("button", { name: "Connexion" });

    fireEvent.change(emailInput, {
      target: { value: "maelgarnier5@gmail.com" },
    });
    fireEvent.change(passwordInput, { target: { value: "testtest" } });
    fireEvent.click(submitBtn);

    await waitFor(() => {
      expect(userService.login).toHaveBeenCalledWith({
        email: "maelgarnier5@gmail.com",
        password: "testtest",
      });
      expect(mockPush).toHaveBeenCalledWith("/secure");
      expect(mockRefresh).toHaveBeenCalled();
    });
  });

  it("displays error message when login fails", async () => {
    vi.mocked(userService.login).mockRejectedValueOnce(
      new Error("Identifiants incorrects."),
    );

    render(
      <NotificationProvider>
        <LoginForm />
      </NotificationProvider>
    );

    const emailInput = screen.getByLabelText("Email");
    const passwordInput = screen.getByLabelText("Mot de passe");
    const submitBtn = screen.getByRole("button", { name: "Connexion" });

    fireEvent.change(emailInput, { target: { value: "bad@ecole.fr" } });
    fireEvent.change(passwordInput, { target: { value: "wrongpass" } });
    fireEvent.click(submitBtn);

    await waitFor(() => {
      expect(screen.getByRole("alert")).toHaveTextContent(
        "Identifiants incorrects.",
      );
    });
  });
});
