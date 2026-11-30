package com.smartboarding.smartboarding_api.infrastructure.fcm;

import com.google.firebase.messaging.BatchResponse;
import com.google.firebase.messaging.FirebaseMessagingException;
import com.google.firebase.messaging.MessagingErrorCode;
import com.google.firebase.messaging.SendResponse;
import org.junit.jupiter.api.Test;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

class FcmAdapterTest {

    /** RNF06: sem Firebase configurado, o envio é ignorado sem lançar erro. */
    @Test
    void semFirebaseNaoEnviaENaoFalha() {
        assertThat(new FcmAdapter().sendToTokens(List.of("t1"), "Aviso", "Mensagem")).isEmpty();
    }

    private static SendResponse ok() {
        SendResponse r = mock(SendResponse.class);
        when(r.isSuccessful()).thenReturn(true);
        return r;
    }

    private static SendResponse falha(MessagingErrorCode code) {
        FirebaseMessagingException e = mock(FirebaseMessagingException.class);
        when(e.getMessagingErrorCode()).thenReturn(code);
        SendResponse r = mock(SendResponse.class);
        when(r.isSuccessful()).thenReturn(false);
        when(r.getException()).thenReturn(e);
        return r;
    }

    /** Só aparelho que o FCM declara sem volta é apagado; falha passageira fica. */
    @Test
    void devolveSoOsTokensInvalidos() {
        List<SendResponse> respostas = List.of(
                ok(),
                falha(MessagingErrorCode.UNREGISTERED),
                falha(MessagingErrorCode.INVALID_ARGUMENT),
                falha(MessagingErrorCode.UNAVAILABLE));
        BatchResponse batch = mock(BatchResponse.class);
        when(batch.getResponses()).thenReturn(respostas);

        assertThat(FcmAdapter.invalidTokens(List.of("t1", "t2", "t3", "t4"), batch))
                .containsExactly("t2", "t3");
    }
}
