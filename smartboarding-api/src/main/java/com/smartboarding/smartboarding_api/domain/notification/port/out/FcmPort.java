package com.smartboarding.smartboarding_api.domain.notification.port.out;

import java.util.List;

public interface FcmPort {
    /** Envia e devolve os tokens que o FCM declarou inválidos (para apagar). */
    List<String> sendToTokens(List<String> tokens, String title, String body);
}
